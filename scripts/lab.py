#!/usr/bin/env python3
"""Secrets locals i inicialització de MinIO. Les operacions són al Makefile."""
import argparse
import json
import os
from pathlib import Path
import secrets
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
ENVIRONMENTS = ('dev', 'prod')

def run(args, **kwargs):
    return subprocess.run(args, check=True, cwd=ROOT, **kwargs)

def config(env):
    return json.loads((ROOT / f'infra/environments/{env}/secrets.auto.tfvars.json').read_text())

def private_write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd = os.open(path, os.O_CREAT | os.O_TRUNC | os.O_WRONLY, 0o600)
    with os.fdopen(fd, 'w') as f:
        f.write(text)
    path.chmod(0o600)

def setup(envs=ENVIRONMENTS):
    for env in envs:
        path = ROOT / f'infra/environments/{env}/secrets.auto.tfvars.json'
        if not path.exists():
            data = {'secrets': {k: secrets.token_urlsafe(24) for k in ('db_admin', 'db_app', 'redis', 'minio', 'grafana')}}
            private_write(path, json.dumps(data, indent=2) + '\n')
        else:
            data = json.loads(path.read_text())
            if "gmail_enabled" in data:
                del data["gmail_enabled"]
                private_write(path, json.dumps(data, indent=2) + '\n')
    print('Configuració local preparada; els secrets existents es conserven.')

def seed(env):
    cfg = config(env)['secrets']
    private_env = dict(os.environ, MINIO_ENDPOINT='minio:9000', MINIO_ROOT_USER='xxaa_admin', MINIO_ROOT_PASSWORD=cfg['minio'])
    run(['docker', 'run', '--rm', '--network', f'xxaa2-{env}-data', '-e', 'MINIO_ENDPOINT', '-e', 'MINIO_ROOT_USER', '-e', 'MINIO_ROOT_PASSWORD', f'xxaa2-web:{env}', 'python', '/app/scripts/seed_storage.py'], env=private_env)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('action', choices=['setup', 'seed', 'credentials'])
    parser.add_argument('environment', nargs='?', choices=[*ENVIRONMENTS, 'all'], default='all')
    args = parser.parse_args()
    envs = ENVIRONMENTS if args.environment == 'all' else [args.environment]
    if args.action == 'setup':
        return setup(envs)
    for env in envs:
        if args.action == 'seed':
            seed(env)
        elif args.action == 'credentials':
            cfg = config(env)['secrets']
            print(f'{env}: Grafana admin / {cfg["grafana"]}\n{env}: MinIO xxaa_admin / {cfg["minio"]}')

if __name__ == '__main__':
    try: main()
    except subprocess.CalledProcessError as exc: sys.exit(exc.returncode)
