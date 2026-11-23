#!/usr/bin/env python3
"""ZIP lliurable amb llista permesa de carpetes i comprovació dels secrets locals."""
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import subprocess
import zipfile

ROOT=Path(__file__).resolve().parents[1]
ALLOWED={'app','assets','config','db','docs','infra','scripts','tests'}
ROOT_FILES={'README.md','Makefile','Dockerfile','requirements.txt','.gitignore','.dockerignore'}
EXCLUDED={'.git','.terraform','.secrets','__pycache__','.venv','enunciats'}

def main():
    sensitive=[]
    for path in ROOT.glob('infra/environments/*/secrets.auto.tfvars.json'):
        sensitive.extend(json.loads(path.read_text()).get('secrets',{}).values())
    files=[]
    for path in sorted(ROOT.rglob('*')):
        if not path.is_file() or path.is_symlink(): continue
        rel=path.relative_to(ROOT)
        if rel.parts[0] not in ALLOWED and str(rel) not in ROOT_FILES: continue
        if EXCLUDED.intersection(rel.parts) or path.name=='secrets.auto.tfvars.json' or '.tfstate' in path.name or path.suffix in ('.tfplan','.pyc','.log'): continue
        data=path.read_bytes()
        if any(secret.encode() in data for secret in sensitive if secret):
            raise SystemExit('Secret detectat: '+str(rel))
        files.append((str(rel),data))
    dist=ROOT/'dist';dist.mkdir(exist_ok=True)
    target=dist/'XXAA_2.zip'
    manifest={'generated_utc':datetime.now(timezone.utc).isoformat(),'files':{name:hashlib.sha256(data).hexdigest() for name,data in files}}
    with zipfile.ZipFile(target,'w',zipfile.ZIP_DEFLATED) as z:
        for name,data in files:z.writestr('XXAA_2/'+name,data)
        z.writestr('XXAA_2/MANIFEST.json',json.dumps(manifest,indent=2))
        history=subprocess.check_output(['git','log','--date=iso-strict','--format=%h %ad %s'],cwd=ROOT,text=True)
        z.writestr('XXAA_2/docs/commits.txt',history)
    with zipfile.ZipFile(target) as z: assert z.testzip() is None
    print(f'ZIP verificat: {target} ({len(files)} fitxers + manifest + historial). Sense secrets, estats Terraform ni volums.')

if __name__=='__main__':main()
