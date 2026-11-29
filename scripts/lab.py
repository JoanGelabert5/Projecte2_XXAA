#!/usr/bin/env python3
"""Secrets locals i inicialització de MinIO. Les operacions són al Makefile."""
import argparse
import getpass
import json
import os
from pathlib import Path
import secrets
import smtplib
import ssl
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

def smtp_setup(envs):
    """Recull i verifica la clau localment; no envia cap correu ni aplica Terraform."""
    if not sys.stdin.isatty():
        raise SystemExit('Executa make smtp-setup des d’un terminal interactiu.')
    configs = {env: config(env) for env in envs}
    username = input('Compte Gmail emissor [joangelabert5@gmail.com]: ').strip() or 'joangelabert5@gmail.com'
    if '@' not in username or any(c.isspace() for c in username):
        raise SystemExit('Adreça de correu no vàlida.')
    password = ''.join(getpass.getpass('Contrasenya d’aplicació de Google (no es mostrarà): ').split())
    if len(password) != 16 or not password.isascii() or not password.isalpha():
        raise SystemExit('Introdueix la clau d’aplicació de Google de 16 lletres, no la contrasenya habitual.')
    print('Comprovant STARTTLS i autenticació amb smtp.gmail.com:587...')
    try:
        with smtplib.SMTP('smtp.gmail.com', 587, timeout=20) as smtp:
            smtp.ehlo()
            smtp.starttls(context=ssl.create_default_context())
            smtp.ehlo()
            smtp.login(username, password)
    except smtplib.SMTPAuthenticationError:
        raise SystemExit('Google ha rebutjat l’autenticació. Revisa el compte i la contrasenya d’aplicació. No s’ha canviat cap fitxer.')
    except (OSError, smtplib.SMTPException):
        raise SystemExit('No s’ha pogut verificar la connexió SMTP segura. Revisa Internet i el port 587. No s’ha canviat cap fitxer.')
    for env, data in configs.items():
        data['smtp_enabled'] = True
        data['smtp_username'] = username
        data['secrets']['smtp'] = password
        private_write(ROOT / f'infra/environments/{env}/secrets.auto.tfvars.json', json.dumps(data, indent=2) + '\n')
        print(f'{env}: credencials SMTP verificades i desades amb permisos 600.')
    print('Encara no s’ha canviat Alertmanager. Aplica Terraform als entorns seleccionats; després comprova el correu real.')

def seed(env):
    cfg = config(env)['secrets']
    private_env = dict(os.environ, MINIO_ENDPOINT='minio:9000', MINIO_ROOT_USER='xxaa_admin', MINIO_ROOT_PASSWORD=cfg['minio'])
    run(['docker', '--host', 'unix:///var/run/docker.sock', 'run', '--rm', '--network', f'xxaa2-{env}-data', '-e', 'MINIO_ENDPOINT', '-e', 'MINIO_ROOT_USER', '-e', 'MINIO_ROOT_PASSWORD', f'xxaa2-web:{env}', 'python', '/app/scripts/seed_storage.py'], env=private_env)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('action', choices=['setup', 'seed', 'credentials', 'smtp-setup'])
    parser.add_argument('environment', nargs='?', choices=[*ENVIRONMENTS, 'all'], default='all')
    args = parser.parse_args()
    envs = ENVIRONMENTS if args.environment == 'all' else [args.environment]
    if args.action == 'setup':
        return setup(envs)
    if args.action == 'smtp-setup':
        return smtp_setup(envs)
    for env in envs:
        if args.action == 'seed':
            seed(env)
        elif args.action == 'credentials':
            cfg = config(env)['secrets']
            print(f'{env}: Grafana admin / {cfg["grafana"]}\n{env}: MinIO xxaa_admin / {cfg["minio"]}')

if __name__ == '__main__':
    try: main()
    except subprocess.CalledProcessError as exc: sys.exit(exc.returncode)
