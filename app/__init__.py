import json
import os
import logging
import socket
import time
import uuid
from urllib.request import urlopen
from urllib.error import URLError
from prometheus_client import CollectorRegistry, Counter, Histogram, Gauge, generate_latest, CONTENT_TYPE_LATEST

import psycopg
import redis
from flask import Flask, jsonify, render_template, request, g, Response
from psycopg.rows import dict_row
from redis.backoff import NoBackoff
from redis.retry import Retry


def create_app(test_config=None):
    app = Flask(__name__)
    app.config.from_mapping(
        APP_ENV=os.getenv("APP_ENV", "dev"),
        INSTANCE_ID=os.getenv("INSTANCE_ID", socket.gethostname()),
        MINIO_URL=os.getenv("MINIO_URL", ""),
        DB_HOST=os.getenv("DB_HOST", "db"),
        DB_PORT=int(os.getenv("DB_PORT", "5432")),
        DB_NAME=os.getenv("DB_NAME", "notes"),
        DB_USER=os.getenv("DB_USER", "notes_app"),
        DB_PASSWORD=os.getenv("DB_PASSWORD", ""),
        CACHE_ENABLED=os.getenv("CACHE_ENABLED", "false").lower() == "true",
        REDIS_HOST=os.getenv("REDIS_HOST", "cache"),
        REDIS_PASSWORD=os.getenv("REDIS_PASSWORD", ""),
        CACHE_TTL=int(os.getenv("CACHE_TTL", "30")),
        MAX_CONTENT_LENGTH=8192,
    )
    if test_config:
        app.config.update(test_config)
    if app.config["CACHE_TTL"] <= 0:
        raise ValueError("CACHE_TTL debe ser mayor que cero")

    registry = CollectorRegistry()
    requests_total = Counter("web_requests_total", "Peticions HTTP", ["method", "route", "status"], registry=registry)
    latency = Histogram("web_request_duration_seconds", "Latència HTTP", ["route"], registry=registry)
    dependency = Gauge("web_dependency_up", "Connexió de les dependències", ["service"], registry=registry)
    logger = logging.getLogger("xxaa.requests")
    if not logger.handlers:
        handler = logging.StreamHandler()
        handler.setFormatter(logging.Formatter("%(message)s"))
        logger.addHandler(handler)
    logger.setLevel(logging.INFO)
    logger.propagate = False

    @app.before_request
    def start_request():
        g.started = time.monotonic()
        g.request_id = uuid.uuid4().hex

    @app.get("/metrics")
    def metrics():
        # Actualitza les dependències sense dependre de visites a la UI.
        status()
        return Response(generate_latest(registry), content_type=CONTENT_TYPE_LATEST)

    @app.get("/health")
    def health():
        return jsonify(status="alive", instance=app.config["INSTANCE_ID"])

    @app.get("/ready")
    def ready():
        # Redis és una optimització: la seva caiguda no retira totes les rèpliques.
        try:
            with connect_db() as connection:
                connection.execute("SELECT 1 FROM notes LIMIT 1")
            return jsonify(status="ready"), 200
        except psycopg.Error:
            return jsonify(status="not_ready"), 503

    @app.get("/api/instance")
    def instance():
        return jsonify(instance=app.config["INSTANCE_ID"], environment=app.config["APP_ENV"])

    @app.get("/assets/<name>")
    def shared_asset(name):
        # Llista tancada: impedeix recorreguts arbitraris i proxy SSRF.
        allowed = {"banner.svg": "image/svg+xml", "guia.txt": "text/plain; charset=utf-8"}
        if name not in allowed:
            return jsonify(error="Fitxer no permès"), 404
        if not app.config["MINIO_URL"]:
            return jsonify(error="MinIO no configurat"), 503
        try:
            with urlopen(f'{app.config["MINIO_URL"]}/statics/{name}', timeout=2) as result:
                return Response(result.read(1048576), content_type=allowed[name], headers={"X-Asset-Store": "minio"})
        except (URLError, OSError):
            return jsonify(error="MinIO no disponible"), 503

    cache = None
    if app.config["CACHE_ENABLED"]:
        cache = redis.Redis(
            host=app.config["REDIS_HOST"],
            password=app.config["REDIS_PASSWORD"],
            decode_responses=True,
            socket_connect_timeout=1,
            socket_timeout=1,
            retry_on_timeout=False,
            retry=Retry(NoBackoff(), 0),
        )

    def connect_db():
        return psycopg.connect(
            host=app.config["DB_HOST"],
            port=app.config["DB_PORT"],
            dbname=app.config["DB_NAME"],
            user=app.config["DB_USER"],
            password=app.config["DB_PASSWORD"],
            connect_timeout=2,
            options="-c statement_timeout=2000",
            row_factory=dict_row,
        )

    @app.after_request
    def response_headers(response):
        elapsed = time.monotonic() - g.started
        route = request.url_rule.rule if request.url_rule else "unmatched"
        response.headers["X-Instance-ID"] = app.config["INSTANCE_ID"]
        response.headers["X-Environment"] = app.config["APP_ENV"]
        response.headers["X-Request-ID"] = g.request_id
        if route not in ("/health", "/ready", "/metrics"):
            requests_total.labels(request.method, route, str(response.status_code)).inc()
            latency.labels(route).observe(elapsed)
            logger.info(json.dumps({"event": "http_request", "environment": app.config["APP_ENV"],
                "instance": app.config["INSTANCE_ID"], "method": request.method, "route": route,
                "status": response.status_code, "duration_ms": round(elapsed * 1000, 2),
                "request_id": g.request_id}, ensure_ascii=False))
        response.headers["Cache-Control"] = "no-store"
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["Content-Security-Policy"] = (
            "default-src 'self'; script-src 'self'; style-src 'self'; "
            "object-src 'none'; frame-ancestors 'none'; base-uri 'self'"
        )
        return response

    @app.get("/")
    def index():
        return render_template("index.html", environment=app.config["APP_ENV"], instance=app.config["INSTANCE_ID"])

    @app.get("/status")
    def status():
        # Nunca consultar este estado desde la cache: debe detectar fallos reales.
        database = "disconnected"
        try:
            with connect_db() as connection:
                connection.execute("SELECT 1 FROM notes LIMIT 1")
            database = "connected"
        except psycopg.Error:
            pass

        cache_status = "not_configured"
        if cache is not None:
            try:
                cache_status = "connected" if cache.ping() else "disconnected"
            except redis.RedisError:
                cache_status = "disconnected"
        storage = "not_configured"
        if app.config["MINIO_URL"]:
            try:
                with urlopen(app.config["MINIO_URL"] + "/minio/health/live", timeout=2):
                    storage = "connected"
            except (URLError, OSError):
                storage = "disconnected"
        dependency.labels("database").set(database == "connected")
        if cache is not None:
            dependency.labels("cache").set(cache_status == "connected")
        if app.config["MINIO_URL"]:
            dependency.labels("storage").set(storage == "connected")
        healthy = database == "connected" and cache_status != "disconnected" and storage != "disconnected"
        return jsonify(
            status="healthy" if healthy else "unhealthy",
            environment=app.config["APP_ENV"],
            instance=app.config["INSTANCE_ID"],
            services={"database": database, "cache": cache_status, "storage": storage},
        ), 200 if healthy else 503

    @app.get("/api/notes")
    def list_notes():
        cache_available = cache is not None
        if cache is not None:
            try:
                saved = cache.get("notes:list")
                if saved is not None:
                    return jsonify(notes=json.loads(saved), source="redis", cache="hit")
            except (redis.RedisError, ValueError):
                cache_available = False

        try:
            with connect_db() as connection:
                rows = connection.execute(
                    "SELECT id, content, created_at FROM notes ORDER BY id DESC LIMIT 100"
                ).fetchall()
            notes = [dict(row, created_at=row["created_at"].isoformat()) for row in rows]
        except psycopg.Error:
            return jsonify(error="No se pueden consultar las notas: PostgreSQL no responde."), 503

        cache_state = "disabled" if cache is None else "unavailable"
        if cache_available:
            try:
                cache.setex("notes:list", app.config["CACHE_TTL"], json.dumps(notes))
                cache_state = "miss"
            except redis.RedisError:
                pass
        return jsonify(notes=notes, source="postgresql", cache=cache_state)

    @app.post("/api/notes")
    def create_note():
        payload = request.get_json(silent=True)
        content = payload.get("content") if isinstance(payload, dict) else None
        if not isinstance(content, str) or not 1 <= len(content.strip()) <= 500:
            return jsonify(error="Escribe una nota de entre 1 y 500 caracteres."), 400
        try:
            with connect_db() as connection:
                note = connection.execute(
                    "INSERT INTO notes (content) VALUES (%s) RETURNING id, content, created_at",
                    (content.strip(),),
                ).fetchone()
            # Salir del contexto confirma la transaccion antes de invalidar la cache.
        except psycopg.Error:
            return jsonify(error="No se ha guardado la nota: PostgreSQL no responde."), 503
        warning = None
        if cache is not None:
            try:
                cache.delete("notes:list")
            except redis.RedisError:
                warning = "Nota guardada. No se pudo invalidar la cache; expirara segun su TTL."
        return jsonify(
            note=dict(note, created_at=note["created_at"].isoformat()), warning=warning
        ), 201

    return app
