#!/usr/bin/env python3
"""Proves reals: HTTP, Terraform, failover, persistència, logs i notificacions."""
import base64
from collections import Counter
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import subprocess
import sys
import time
from urllib.error import HTTPError
from urllib.parse import urlencode
from urllib.request import Request, urlopen
import uuid

from lab import ROOT, config

PORTS = {'dev': {'web':8080,'grafana':3000,'prometheus':9090,'alertmanager':9093,'mailpit':8025}, 'prod': {'web':8081,'grafana':3001,'prometheus':9091,'alertmanager':9094,'mailpit':8026}}

def report(message):
    print(message, flush=True)

def request(env, service, path, data=None, auth=False):
    headers = {}
    if data is not None:
        headers['Content-Type'] = 'application/json'
        data = json.dumps(data).encode()
    if auth:
        token = base64.b64encode(('admin:' + config(env)['secrets']['grafana']).encode()).decode()
        headers['Authorization'] = 'Basic ' + token
    req = Request(f'http://127.0.0.1:{PORTS[env][service]}{path}', data=data, headers=headers)
    try: response = urlopen(req, timeout=12)
    except HTTPError as exc: response = exc
    raw = response.read()
    parsed = json.loads(raw) if 'application/json' in response.headers.get('Content-Type','') else raw.decode()
    return response.status, parsed, response.headers

def get(env,service,path,**kwargs):
    code,data,_ = request(env,service,path,**kwargs)
    assert code == 200, f'{env} {service} {path}: HTTP {code}'
    return data

def query(env,expr):
    return get(env,'prometheus','/api/v1/query?'+urlencode({'query':expr}))['data']['result']

def wait_until(fn,timeout=120,label='condició'):
    end=time.monotonic()+timeout
    last=None
    while time.monotonic()<end:
        try:
            last=fn()
            if last: return last
        except (OSError, AssertionError, KeyError) as exc: last=str(exc)
        time.sleep(3)
    raise AssertionError(f'Temps esgotat: {label}; darrer resultat: {last}')

def docker(*args):
    return subprocess.check_output(['docker', '--host', 'unix:///var/run/docker.sock',*args],text=True).strip()

def wait_web(env):
    return wait_until(lambda: get(env,'web','/status')['status']=='healthy',label=f'{env} saludable')

def metrics_and_logs(env):
    wait_until(lambda: query(env,'up') and all(x['value'][1]=='1' for x in query(env,'up')),label=f'{env}: targets Prometheus')
    assert query(env,'container_memory_working_set_bytes{name!=""}'), 'Manca memòria real de contenidors'
    wait_until(lambda: query(env,'rate(container_cpu_usage_seconds_total{name!=""}[1m])'),label='CPU cAdvisor')
    wait_until(lambda: query(env,'nginx_up') and all(x['value'][1]=='1' for x in query(env,'nginx_up')),label='Nginx disponible segons exporter')
    assert query(env,'nginx_http_requests_total'), 'Manquen mètriques Nginx'
    get(env,'grafana','/api/health')
    dash=get(env,'grafana','/api/dashboards/uid/xxaa2',auth=True)
    assert any(p['type']=='logs' for p in dash['dashboard']['panels'])
    # Correlaciona una petició única amb el log real consultat a través de Grafana.
    code,data,headers=request(env,'web','/api/instance')
    rid=headers['X-Request-ID']
    logquery='{environment="'+env+'",service="web"} |= "'+rid+'"'
    path='/api/datasources/proxy/uid/loki/loki/api/v1/query_range?'+urlencode({'query':logquery,'limit':10})
    logs=wait_until(lambda: get(env,'grafana',path,auth=True)['data']['result'],label=f'log {rid} a Grafana')
    assert logs
    proxyquery='{environment="'+env+'",service="lb"} |= "'+rid+'"'
    proxypath='/api/datasources/proxy/uid/loki/loki/api/v1/query_range?'+urlencode({'query':proxyquery,'limit':10})
    wait_until(lambda: get(env,'grafana',proxypath,auth=True)['data']['result'],label='log Nginx correlacionat')
    report(f'PASS {env}: mètriques CPU/memòria, Nginx UP amb comptador HTTP, tots els targets UP, dashboard i logs web/Nginx correlacionats a Grafana ({rid}).')

def smoke():
    markers={}
    for env,n in [('dev',2),('prod',3)]:
        wait_web(env)
        counts=Counter(get(env,'web','/api/instance')['instance'] for _ in range(n*6))
        assert len(counts)==n, counts
        assert max(counts.values())-min(counts.values())<=1, counts
        html=get(env,'web','/')
        assert 'HTML servit per xxaa2-'+env in html
        assert request(env,'web','/api/instance')[2].get('Server','').lower()=='nginx', 'El frontal no és Nginx'
        code,asset,headers=request(env,'web','/assets/banner.svg')
        assert code==200 and '<svg' in asset and headers['X-Asset-Store']=='minio'
        marker=f'Evidència {env} · il·lusió 😀 {uuid.uuid4().hex[:10]}'
        markers[env]=marker
        code,note,_=request(env,'web','/api/notes',data={'content':marker})
        assert code==201 and note['note']['content']==marker
        notes=get(env,'web','/api/notes')
        assert any(x['content']==marker for x in notes['notes'])
        if env=='prod':
            docker('exec','xxaa2-prod-redis','redis-cli','DEL','notes:list')
            a=get(env,'web','/api/notes');b=get(env,'web','/api/notes')
            assert a['cache']=='miss' and b['cache']=='hit', (a['cache'],b['cache'])
        else: assert notes['cache']=='disabled'
        report(f'PASS {env}: HTTP, UI, Unicode, PostgreSQL, MinIO i balanceig {dict(counts)}.')
        metrics_and_logs(env)
    for env,other in [('dev','prod'),('prod','dev')]:
        assert all(n['content']!=markers[other] for n in get(env,'web','/api/notes')['notes'])
    report('PASS: dev i prod simultanis, dades aïllades i Redis MISS → HIT a prod.')

def ha():
    name='xxaa2-prod-web-1'
    wait_web('prod')
    try:
        docker('stop',name)
        # Primer trànsit immediat: Nginx ha de detectar la fallada passivament.
        counts=Counter(get('prod','web','/api/instance')['instance'] for _ in range(24))
        assert name not in counts and len(counts)==2,counts
        marker='POST amb una rèplica caiguda '+uuid.uuid4().hex
        code,note,_=request('prod','web','/api/notes',data={'content':marker})
        assert code==201 and sum(n['content']==marker for n in get('prod','web','/api/notes')['notes'])==1
        report('PASS: POST durant la caiguda desat una vegada i llegit correctament.')
        report(f'PASS: una rèplica prod aturada; 24/24 peticions HTTP 200 a {dict(counts)}.')
    finally:
        docker('start',name)
        wait_web('prod')
    wait_until(lambda: all(x['value'][1]=='1' for x in query('prod','up{job="web"}')),label='recuperació 3 rèpliques')
    wait_until(lambda: name in {get('prod','web','/api/instance')['instance'] for _ in range(12)},label='Nginx reincorpora la rèplica després de fail_timeout')
    report('PASS: Nginx torna a enviar peticions a la rèplica recuperada.')
    before=int(docker('inspect',name,'--format','{{.RestartCount}}'))
    try:
        # La sortida del procés s'origina dins el contenidor. docker stop/kill és una ordre administrativa.
        docker('exec',name,'python','-c','import os,signal; os.kill(1, signal.SIGTERM)')
        wait_until(lambda: int(docker('inspect',name,'--format','{{.RestartCount}}'))>before,label='reinici automàtic prod')
        wait_web('prod')
        report('PASS: Docker reinicia automàticament prod quan finalitza el procés Gunicorn dins el contenidor.')
    finally:
        if docker('inspect',name,'--format','{{.State.Running}}')=='false': docker('start',name)
    dev='xxaa2-dev-web-1'
    try:
        docker('stop',dev);time.sleep(4)
        assert docker('inspect',dev,'--format','{{.State.Running}}')=='false'
        assert docker('inspect',dev,'--format','{{.HostConfig.RestartPolicy.Name}}')=='no'
        report('PASS: dev no força reinici ni alta disponibilitat; la rèplica aturada es manté aturada.')
    finally: docker('start',dev)
    try:
        docker('stop','xxaa2-prod-redis')
        state=request('prod','web','/status')
        assert state[0]==503 and state[1]['services']['cache']=='disconnected'
        notes=get('prod','web','/api/notes')
        assert notes['source']=='postgresql' and notes['cache']=='unavailable'
        report('PASS: Redis caigut es reflecteix a /status, però Nginx manté la web operativa amb PostgreSQL.')
    finally:
        docker('start','xxaa2-prod-redis');wait_web('prod')

def persistence():
    env='prod'
    marker='Persistència '+uuid.uuid4().hex
    code,note,_=request(env,'web','/api/notes',data={'content':marker});assert code==201
    name='xxaa2-prod-db';old=docker('inspect',name,'--format','{{.Id}}')
    proc=subprocess.run(['terraform','-chdir=infra/environments/prod','apply','-input=false','-auto-approve','-no-color','-replace=module.postgresql.docker_container.postgresql'],cwd=ROOT,capture_output=True,text=True)
    assert proc.returncode==0,proc.stderr[-2000:]
    new=docker('inspect',name,'--format','{{.Id}}');assert old!=new
    wait_web(env)
    sql='SELECT content FROM notes WHERE id='+str(note['note']['id'])
    result=docker('exec',name,'sh','-c','PGPASSWORD="$DB_PASSWORD" psql -h 127.0.0.1 -U "$DB_USER" -d "$POSTGRES_DB" -At -c "$1"','sh',sql)
    assert result==marker
    report(f'PASS: PostgreSQL recreat {old[:12]} → {new[:12]}; nota #{note["note"]["id"]} conservada i comprovada per SQL directe.')

    # Objecte diferent dels estàtics de seed: la inicialització no el pot regenerar.
    key='prova-persistencia-' + uuid.uuid4().hex + '.txt'
    value='Objecte persistent ' + uuid.uuid4().hex
    credentials=dict(os.environ, MINIO_ROOT_PASSWORD=config(env)['secrets']['minio'], PROBE_KEY=key, PROBE_VALUE=value)
    snippet="""import os,io
from minio import Minio
c=Minio('minio:9000',access_key='xxaa_admin',secret_key=os.environ['MINIO_ROOT_PASSWORD'],secure=False)
key=os.environ['PROBE_KEY']; value=os.environ['PROBE_VALUE'].encode()
if os.environ['PROBE_MODE']=='write': c.put_object('statics',key,io.BytesIO(value),len(value))
else:
 r=c.get_object('statics',key)
 try: assert r.read()==value
 finally: r.close();r.release_conn()
print('objecte verificat')
"""
    def probe(mode):
        subprocess.run(['docker', '--host', 'unix:///var/run/docker.sock','run','--rm','--network','xxaa2-prod-data','-e','MINIO_ROOT_PASSWORD','-e','PROBE_KEY','-e','PROBE_VALUE','-e','PROBE_MODE','xxaa2-web:prod','python','-c',snippet],check=True,env=dict(credentials,PROBE_MODE=mode),capture_output=True,text=True)
    probe('write')
    old=docker('inspect','xxaa2-prod-minio','--format','{{.Id}}')
    proc=subprocess.run(['terraform','-chdir=infra/environments/prod','apply','-input=false','-auto-approve','-no-color','-replace=module.minio.docker_container.minio'],cwd=ROOT,capture_output=True,text=True)
    assert proc.returncode==0,proc.stderr[-2000:]
    new=docker('inspect','xxaa2-prod-minio','--format','{{.Id}}');assert old!=new
    probe('read')
    report(f'PASS: MinIO recreat {old[:12]} → {new[:12]}; objecte únic {key} conservat al volum.')

def monitoring():
    services=('prometheus','grafana','loki','alloy','cadvisor','alertmanager','socket-proxy','mailpit','nginx-exporter')
    for env in ('dev','prod'):
        names=[f'xxaa2-{env}-{s}' for s in services]
        try:
            docker('stop',*names)
            for _ in range(6):
                assert get(env,'web','/status')['status']=='healthy'
            assert get(env,'web','/assets/guia.txt')
            report(f'PASS {env}: tota la monitorització aturada; web, PostgreSQL, caché configurada i MinIO operatius.')
        finally: docker('start',*names)
        wait_web(env)
    report('PASS: monitorització reiniciada als dos entorns.')

def alert():
    env='prod';name='xxaa2-prod-web-1'
    assert docker('inspect',name,'--format','{{.State.Running}}')=='true', 'Cal arrencar la rèplica abans de provar una alerta nova'
    wait_until(lambda: query(env,'up{job="web"}') and all(x['value'][1]=='1' for x in query(env,'up{job="web"}')),label='totes les rèpliques UP abans de la demo')
    wait_until(lambda: not [a for a in get(env,'alertmanager','/api/v2/alerts') if a['labels']['alertname']=='WebReplicaDown'],timeout=180,label='resolució de qualsevol alerta anterior')
    old_ids={m['ID'] for m in get(env,'mailpit','/api/v1/messages').get('messages',[])}
    try:
        docker('stop',name)
        report('Provocada una caiguda real: up{job="web"}=0. Esperant el llindar d’1 minut i la notificació...')
        def active():
            return [a for a in get(env,'alertmanager','/api/v2/alerts') if a['labels']['alertname']=='WebReplicaDown']
        alerts=wait_until(active,timeout=180,label='WebReplicaDown a Alertmanager')
        report('PASS: regla Prometheus WebReplicaDown en firing i rebuda per Alertmanager.')
        messages=wait_until(lambda: [m for m in get(env,'mailpit','/api/v1/messages').get('messages',[]) if m['ID'] not in old_ids and 'WebReplicaDown' in m['Subject']],timeout=90,label='nou correu WebReplicaDown a Mailpit')
        assert messages
        before_recovery_ids={m['ID'] for m in get(env,'mailpit','/api/v1/messages').get('messages',[])}
        report('PASS: nou correu SMTP capturat a Mailpit per joangelabert5@gmail.com.')
        if config(env).get('smtp_enabled', False):
            report('SMTP real configurat: comprova també el correu FIRING a Gmail. La còpia a Mailpit no acredita l’entrega externa.')
        else:
            report('Enviament extern desactivat; entrega local de demostració.')

    finally:
        docker('start',name);wait_web(env)
    wait_until(lambda: not [a for a in get(env,'alertmanager','/api/v2/alerts') if a['labels']['alertname']=='WebReplicaDown'],timeout=180,label='alerta resolta')
    resolved=wait_until(lambda: [m for m in get(env,'mailpit','/api/v1/messages').get('messages',[]) if m['ID'] not in before_recovery_ids and 'RESOLVED' in m['Subject'] and 'WebReplicaDown' in m['Subject']],timeout=90,label='correu de recuperació')
    report('PASS: rèplica recuperada, alerta resolta i correu RESOLVED capturat.')
    if config(env).get('smtp_enabled', False):
        report('Comprova també el correu RESOLVED a Gmail; aquest test no consulta la bústia externa.')


def nginx():
    """Comprova DNS amb canvi real d'IP i distingeix salut del proxy/exporter."""
    env='prod';name='xxaa2-prod-web-1';network='xxaa2-prod-front'
    def address():
        return json.loads(docker('inspect',name))[0]['NetworkSettings']['Networks'][network]['IPAddress']
    wait_web(env)
    old_ip=address();lb_id=docker('inspect','xxaa2-prod-lb','--format','{{.Id}}')
    holder='xxaa2-dns-probe-'+uuid.uuid4().hex[:8]
    try:
        # Reserva temporalment l'IP antiga per forçar una IP diferent en recrear la web.
        docker('network','disconnect',network,name)
        docker('run','-d','--rm','--name',holder,'--network',network,'--ip',old_ip,'--memory','64m',
               'xxaa2-web:prod','python','-c','import time; time.sleep(180)')
        proc=subprocess.run(['terraform','-chdir=infra/environments/prod','apply','-input=false','-auto-approve','-no-color',
                            '-replace=module.web[0].docker_container.web'],cwd=ROOT,capture_output=True,text=True)
        assert proc.returncode==0,proc.stderr[-2000:]
        new_ip=address();assert new_ip!=old_ip,(old_ip,new_ip)
        wait_until(lambda: name in {get(env,'web','/api/instance')['instance'] for _ in range(12)},label='DNS Nginx amb IP nova')
        assert docker('inspect','xxaa2-prod-lb','--format','{{.Id}}')==lb_id
        report(f'PASS: web recreada amb IP {old_ip} → {new_ip}; Nginx la reincorpora sense recrear ni recarregar el balancejador.')
    finally:
        subprocess.run(['docker', '--host', 'unix:///var/run/docker.sock','rm','-f',holder],capture_output=True)
        # Si apply falla abans de recrear-la, restableix la connexió temporalment retirada.
        current=subprocess.run(['docker', '--host', 'unix:///var/run/docker.sock','inspect',name],capture_output=True,text=True)
        if current.returncode==0 and network not in json.loads(current.stdout)[0]['NetworkSettings']['Networks']:
            docker('network','connect','--alias','web-1',network,name)
    try:
        docker('stop','xxaa2-prod-lb')
        wait_until(lambda: any(x['value'][1]=='0' for x in query(env,'nginx_up')),label='nginx_up=0')
        assert all(x['value'][1]=='1' for x in query(env,'up{job="nginx"}'))
        report('PASS: Nginx aturat → nginx_up=0 mentre l exporter continua UP; la regla NginxDown pot distingir la fallada.')
    finally:
        docker('start','xxaa2-prod-lb')
        wait_web(env)
    wait_until(lambda: query(env,'nginx_up') and all(x['value'][1]=='1' for x in query(env,'nginx_up')),label='Nginx recuperat')
    report('PASS: Nginx recuperat amb nginx_up=1.')

if __name__=='__main__':
    action=sys.argv[1] if len(sys.argv)>1 else 'smoke'
    if action not in ('smoke','ha','persistence','monitoring','alert','nginx'): raise SystemExit('Prova desconeguda')
    folder=ROOT/'docs/evidencies';folder.mkdir(parents=True,exist_ok=True)
    path=folder/(datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%SZ')+'-'+action+'.txt')
    class Tee:
        def __init__(self,file):self.file=file
        def write(self,s):sys.__stdout__.write(s);self.file.write(s)
        def flush(self):sys.__stdout__.flush();self.file.flush()
    with path.open('w') as file:
        sys.stdout=Tee(file)
        report('Execució UTC: '+datetime.now(timezone.utc).isoformat())
        try:
            globals()[action]()
            report('RESULTAT: PASS')
        except Exception as exc:
            report('RESULTAT: FAIL — '+str(exc));raise
        finally: sys.stdout=sys.__stdout__
    print('Evidència: '+str(path.relative_to(ROOT)))
