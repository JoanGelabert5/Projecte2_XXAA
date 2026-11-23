"""Inicialització idempotent de MinIO; només aquest procés rep les claus arrel."""
import json
import os
import time
from pathlib import Path
from minio import Minio

client = Minio(os.environ["MINIO_ENDPOINT"], access_key=os.environ["MINIO_ROOT_USER"], secret_key=os.environ["MINIO_ROOT_PASSWORD"], secure=False)
for attempt in range(60):
    try:
        if not client.bucket_exists("statics"):
            client.make_bucket("statics")
        break
    except Exception:
        if attempt == 59:
            raise
        time.sleep(2)
client.set_bucket_policy("statics", json.dumps({"Version": "2012-10-17", "Statement": [{"Effect": "Allow", "Principal": {"AWS": ["*"]}, "Action": ["s3:GetObject"], "Resource": ["arn:aws:s3:::statics/*"]}]}))
for path in sorted(Path('/app/assets').iterdir()):
    mime = "image/svg+xml" if path.suffix == ".svg" else "text/plain; charset=utf-8"
    client.fput_object("statics", path.name, str(path), content_type=mime)
    print(f"MinIO: statics/{path.name} carregat", flush=True)
