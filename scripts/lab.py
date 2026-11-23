#!/usr/bin/env python3
"""Operacions locals. Terraform és l'únic gestor de la infraestructura persistent."""
import argparse
import json
import os
from pathlib import Path
import secrets
import subprocess
import sys
import time
import urllib.request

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

def setup():
    for env in ENVIRONMENTS:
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

def terraform(env, *args):
    return run(['terraform', f'-chdir=infra/environments/{env}', *args])

def seed(env):
    cfg = config(env)['secrets']
    private_env = dict(os.environ, MINIO_ENDPOINT='minio:9000', MINIO_ROOT_USER='xxaa_admin', MINIO_ROOT_PASSWORD=cfg['minio'])
    run(['docker', 'run', '--rm', '--network', f'xxaa2-{env}-data', '-e', 'MINIO_ENDPOINT', '-e', 'MINIO_ROOT_USER', '-e', 'MINIO_ROOT_PASSWORD', f'xxaa2-web:{env}', 'python', '/app/scripts/seed_storage.py'], env=private_env)

def status(env):
    run(['docker', 'ps', '-a', '--filter', 'label=xxaa.project=practica2', '--filter', f'label=xxaa.environment={env}', '--format', 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'])

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('action', choices=['setup','init','plan','up','stop','start','status','seed','credentials','unit','package','down'])
    parser.add_argument('environment', nargs='?', choices=[*ENVIRONMENTS, 'all'], default='all')
    args = parser.parse_args()
    envs = ENVIRONMENTS if args.environment == 'all' else [args.environment]
    if args.action == 'setup': return setup()
    if args.action == 'package': return run([sys.executable, 'scripts/package.py'])
    for env in envs:
        if args.action in ('init', 'up', 'plan'):
            setup()
            terraform(env, 'init', '-input=false')
        if args.action == 'up': terraform(env, 'apply', '-input=false', '-auto-approve')
        elif args.action == 'plan': terraform(env, 'plan', '-input=false')
        elif args.action == 'seed': seed(env)
        elif args.action == 'status': status(env)
        elif args.action == 'down':
            services = ('web','lb','db','redis','minio','prometheus','grafana','loki','alloy','cadvisor','alertmanager','mailpit','socket_proxy','nginx_exporter')
            targets = ['-target=module.environment.module.' + name for name in services]
            terraform(env, 'destroy', '-auto-approve', '-input=false', *targets)
            print(f'{env}: contenidors retirats; es conserven volums, xarxes, imatges i estat Terraform.')
        elif args.action in ('stop', 'start'):
            names = subprocess.check_output(['docker','ps','-a','--filter','label=xxaa.project=practica2','--filter',f'label=xxaa.environment={env}','--format','{{.Names}}'],text=True).split()
            if names: run(['docker', args.action, *names])
        elif args.action == 'credentials':
            cfg = config(env)['secrets']
            print(f'{env}: Grafana admin / {cfg["grafana"]}\n{env}: MinIO xxaa_admin / {cfg["minio"]}')
        elif args.action == 'unit':
            run(['docker','run','--rm',f'xxaa2-web:{env}','python','-m','unittest','discover','-s','tests','-v'])

if __name__ == '__main__':
    try: main()
    except subprocess.CalledProcessError as exc: sys.exit(exc.returncode)
