FROM python:3.13-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt && groupadd --gid 10001 web && useradd --uid 10001 --gid web --no-create-home web
COPY app/ ./app/
COPY scripts/seed_storage.py /app/scripts/seed_storage.py
COPY assets/ /app/assets/
COPY tests/ /app/tests/
USER 10001:10001
EXPOSE 5000
# Un procés per contenidor evita registres Prometheus separats entre workers.
CMD ["gunicorn", "--bind", "0.0.0.0:5000", "--workers", "1", "--threads", "4", "--error-logfile", "-", "app:create_app()"]
