# Xarxes Avançades · Pràctica 2

Infraestructura com a codi amb **Terraform i el provider Docker**, a partir de l'aplicació de notes de la pràctica 1. Desenvolupament i producció funcionen simultàniament: **2 rèpliques a dev i 3 a prod**, amb Nginx, PostgreSQL, MinIO independent i una plataforma de mètriques i logs per entorn. Producció incorpora Redis.

Les alertes s'envien per SMTP a **Mailpit**, un servidor dins Docker, i es consulten a la seva bústia web. Opcionalment, Alertmanager envia també al Gmail real `joangelabert5@gmail.com` mitjançant `smtp.gmail.com:587` amb STARTTLS i una contrasenya d'aplicació. L'enviament extern està desactivat per defecte fins que es configuren les credencials locals i s'aplica Terraform.

La revisió de lliurament pren com a referència únicament **Pràctica 2 - Infraestructure as Code-1.pdf**. [Guia d’estudi](docs/estudi.md) · [Presentació de 10–15 minuts](docs/defensa.md) · [Resultats verificats](docs/resultats.md).

## Arrencada

Requisits: Linux amb Docker Engine accessible a `/var/run/docker.sock`, Terraform 1.7 o posterior (inferior a 2), Python 3 i Make. Recomanat: 8 GB de RAM disponibles i uns 10 GB de disc per a imatges i compilació. En un Ubuntu nou, Make es pot instal·lar amb `sudo apt install make`; en aquest ordinador ja hi ha una còpia local a `~/.local/bin/make`. La primera arrencada necessita Internet per descarregar imatges, el provider i compilar MinIO. Les dependències Python s'instal·len dins la imatge.

```bash
cd ~/Escritorio/XXAA_2
export PATH="$HOME/.local/bin:$PATH"
unset DOCKER_CONTEXT DOCKER_HOST
make setup
make up
make status
make credentials
```

`make setup` genera els secrets locals una vegada, conservant els que ja existeixen. `make up` inicialitza Terraform i aplica dev i prod. Els dos queden en marxa. `make credentials` mostra **només al teu terminal** les contrasenyes de Grafana i MinIO; no incloguis aquesta sortida en captures o commits.

| Servei | Dev | Prod |
| --- | --- | --- |
| Web a través d'Nginx | http://127.0.0.1:8080 | http://127.0.0.1:8081 |
| Grafana (usuari `admin`) | http://127.0.0.1:3000 | http://127.0.0.1:3001 |
| Prometheus | http://127.0.0.1:9090 | http://127.0.0.1:9091 |
| Alertmanager | http://127.0.0.1:9093 | http://127.0.0.1:9094 |
| MinIO (usuari `xxaa_admin`) | http://127.0.0.1:9001 | http://127.0.0.1:9101 |
| Bústia SMTP Mailpit | http://127.0.0.1:8025 | http://127.0.0.1:8026 |

Tots els ports publicats escolten només a `127.0.0.1`. PostgreSQL, Redis, l'API S3, Loki, Alloy, cAdvisor i l'API Docker no publiquen ports al host. Si algun port ja està ocupat, canvia'l al bloc `ports` del servei a `main.tf` o `monitoring.tf` de l'entorn; actualitza també `outputs.tf` i els ports de les proves a `scripts/verify.py`.

El provider queda fixat a `kreuzwerker/docker 4.6.0`, amb els fitxers de bloqueig versionats. Les imatges tenen etiquetes explícites; els digests de les imatges realment provades es documenten a les evidències. Les etiquetes, incloses les de PostgreSQL i Redis, no són garantia d'immutabilitat futura.

## Arquitectura

```mermaid
flowchart TB
  Browser["Navegador"]
  subgraph DEV["DEV · xarxes, volums i estat propis"]
    DLB["Nginx :8080 · round-robin"] --> DW["Flask + Gunicorn · 2 rèpliques"]
    DW --> DDB["PostgreSQL + volum"]
    DW --> DS["MinIO + volum · bucket statics"]
    DP["Prometheus + cAdvisor"] --> DW
    DP --> DE["Exporter Nginx"] --> DLB
    DG["Grafana"] --> DP
    DG --> DL["Loki"]
    DA["Alloy"] --> DL
    DP --> DAM["Alertmanager"] --> DM["Mailpit :8025"]
  end
  subgraph PROD["PROD · xarxes, volums i estat propis"]
    PLB["Nginx :8081 · round-robin"] --> PW["Flask + Gunicorn · 3 rèpliques"]
    PW --> PDB["PostgreSQL + volum"]
    PW --> R["Redis · TTL 30 s"]
    PW --> PS["MinIO + volum · bucket statics"]
    PP["Prometheus + cAdvisor"] --> PW
    PP --> PE["Exporter Nginx"] --> PLB
    PG["Grafana"] --> PP
    PG --> LL["Loki"]
    PA["Alloy"] --> LL
    PP --> PAM["Alertmanager"] --> PM["Mailpit :8026"]
  end
  Browser --> DLB
  Browser --> PLB
  Docker["Logs stdout/stderr dels contenidors"] --> DA
  Docker --> PA
```

Cada entorn té quatre xarxes Docker: `front` per al balancejador i les webs; `data`, interna, per a PostgreSQL, Redis i MinIO; `monitor` per a observabilitat; i `docker_api`, interna, només per a Alloy i el proxy de lectura de Docker. Prometheus s'uneix també a `front` i `data` per recollir les mètriques. MinIO s'uneix a `monitor` per permetre publicar la consola local; la seva API S3 continua sense port publicat. Els noms dels recursos comencen per `xxaa2-dev-` o `xxaa2-prod-`.

| Decisió | Dev | Prod |
| --- | --- | --- |
| Rèpliques web | 2 | 3 |
| Balanceig i identificació visual | Sí | Sí |
| Reinici automàtic de web, dades i balancejador | No | `unless-stopped` |
| Redis | No, segons la configuració actual | Sí, lectura real i invalidació en escriure |
| MinIO | Instància i volum propis | Instància i volum propis |
| Mètriques, logs i alertes SMTP locals | Sí | Sí |
| Alta disponibilitat de monitorització | No | No |

La configuració actual utilitza Redis només a prod. L'enunciat de la pràctica 2 explicita la caché a producció i també demana desplegar tots els serveis a dev; es manté la decisió de caché només a prod acordada durant el desenvolupament. La resta dels components es despleguen als dos entorns.

## Per què Nginx i round-robin?

Nginx és el servidor i proxy invers treballat a classe. El bloc `upstream` agrupa les rèpliques i `proxy_pass` hi encamina les peticions. Terraform renderitza la configuració, i el DNS Docker permet resoldre les IP quan es recrea una web. Usam Nginx Open Source `1.30.7-alpine`.

Hem seleccionat **round-robin, el mètode per defecte de Nginx** perquè les rèpliques tenen la mateixa imatge i el mateix límit de memòria, i serveixen peticions curtes semblants. No guarden sessions ni notes localment: les dades són a PostgreSQL, la caché a Redis i els fitxers a MinIO. Per tant, no necessitam afinitat de sessió. La prova d'integració comprova un repartiment de 6 peticions per rèplica en una sèrie sense trànsit competidor.

`least_conn` seria una alternativa si predominassin connexions llargues o peticions de durades molt diferents; round-robin no mesura la càrrega de CPU ni garanteix temps de resposta idèntics. No s'afirma que un algoritme sigui millor en tots els casos.

Nginx Open Source usa **detecció passiva de fallades**: `max_fails=1 fail_timeout=5s` marca temporalment un servidor com a no disponible quan una petició detecta un error de connexió o timeout. Després de 5 s es pot tornar a provar amb trànsit real. No fa sondes actives periòdiques a `/ready`; Docker continua fent aquest healthcheck, però Nginx no llegeix el seu resultat.

`proxy_next_upstream error timeout` permet passar a un altre backend, amb un màxim d'intents igual al nombre de rèpliques i un pressupost de reintents de 5 s. No activam `non_idempotent`: Nginx no reenvia a un altre backend un POST que ja s'ha enviat. Tampoc reintentam respostes HTTP 5xx de l'aplicació. Una petició en curs pot fallar durant una avaria; no hi ha garantia absoluta de zero errors.

La zona compartida `zone web_backends 64k` comparteix l'estat entre els dos workers Nginx. `resolver 127.0.0.11 valid=5s` i `resolve` actualitzen els noms Docker sense reiniciar el balancejador quan canvien les IP de les webs.

La UI mostra separadament **la rèplica que ha servit l'HTML** i **la darrera petició manual**. Cada resposta inclou `X-Instance-ID`, `X-Environment` i un `X-Request-ID`. Les consultes automàtiques i els recursos estàtics també passen pel balancejador; no s'ha d'esperar que dos clics consecutius recorrin una seqüència exacta si hi ha altre trànsit.

### Abast de l'alta disponibilitat

Prod tolera la pèrdua d'una rèplica web i reinicia els processos que fallen. Les rèpliques comparteixen les dependències del seu entorn. **Nginx, PostgreSQL, Redis, MinIO i el host són instàncies úniques**: aquesta és una simulació de tolerància a fallades de la capa web en un sol host, no una arquitectura distribuïda sense punts únics de fallada. Dev permet que les rèpliques quedin aturades. La monitorització pot caure a qualsevol entorn sense aturar la web.

## Aplicació, dades i MinIO

Es conserva el flux de la pràctica 1: crear i llegir notes amb SQL parametritzat, connexions amb temps límit, usuari SQL limitat a `SELECT`/`INSERT` i volum persistent. S'ha corregit la conversió anterior a ASCII perquè accents i emojis es conservin també a les respostes.

A prod, la primera lectura de notes omple Redis (`miss`); les següents usen la còpia (`hit`). Escriure una nota invalida la clau `notes:list`. El TTL és de 30 segons. Si Redis falla, es llegeix de PostgreSQL. La caché no ofereix consistència estricta entre una lectura i una escriptura concurrents: el TTL limita l'antiguitat possible de la còpia.

Cada MinIO conserva el bucket `statics` en un volum propi. Terraform executa una inicialització idempotent amb `scripts/seed_storage.py`, que carrega `assets/banner.svg` i `assets/guia.txt`. Totes les rèpliques d'un entorn llegeixen els mateixos objectes. La web serveix `/assets/banner.svg` i `/assets/guia.txt` des de MinIO, i marca `X-Asset-Store: minio`; la llista de noms permesos impedeix que es converteixi en un proxy arbitrari. Les credencials arrel de MinIO només les rep la inicialització; la web usa lectura anònima del bucket estàtic dins la xarxa interna.

La comunitat MinIO va passar a distribuir codi font. El Dockerfile compila el tag `RELEASE.2025-10-15T17-29-55Z` en una etapa Go i copia el binari a la imatge final. La construcció no usa una imatge comunitària de tercers ni `latest`. Aquesta versió s'ha seleccionat per reproduir el laboratori i no implica una garantia de manteniment futur.

### Comprovacions de salut

| Ruta o component | Què comprova |
| --- | --- |
| `/health` | El procés web respon. |
| `/ready` | PostgreSQL respon i la taula és accessible; Docker la fa servir com a healthcheck de la web. |
| `/status` | PostgreSQL, Redis si està configurat, i MinIO; 503 si falla una dependència. La UI ho consulta cada 5 s. |
| `/metrics` | Mètriques HTTP i estat actual de les dependències per a Prometheus. |
| PostgreSQL / Redis | Consulta SQL autenticada / `PING` autenticat. |
| MinIO / Loki / Alloy / Grafana / Prometheus / Alertmanager | Endpoint HTTP de salut o disponibilitat. |
| Nginx / proxy Docker | Endpoint HTTP local / `/_ping` de Docker a través del proxy. |
| cAdvisor / Mailpit | Healthcheck inclòs en la imatge. |

`/ready` no exigeix Redis ni MinIO: una avaria compartida d'aquests serveis no ha de marcar totes les webs com a no preparades. La UI pot continuar informant de l'avaria. `unhealthy` no significa reinici automàtic: la política Docker actua quan el procés acaba, i Nginx controla l'encaminament.

## Mètriques i logs a Grafana

Hi ha **30 contenidors: 14 dev i 16 prod**. La substitució d'HAProxy per Nginx incorpora un exporter oficial per entorn (`nginx/nginx-prometheus-exporter:1.5.1`, límit 64 MiB). Nginx OSS exposa `/stub_status` al port intern 8082; l'exporter converteix els comptadors reals de connexions i peticions al format Prometheus, al port intern 9113. Cap dels dos ports es publica al host. `up{job="nginx"}` comprova l'exporter i `nginx_up` comprova que aquest pot consultar Nginx. L'exporter mínim no inclou shell ni healthcheck Docker: la seva disponibilitat es comprova a Prometheus. No és una dependència de funcionament de la web. El comptador global de Nginx inclou també les consultes internes de salut i stub_status; per això no coincideix exactament amb el comptador HTTP de Flask.

Grafana es provisiona automàticament amb les fonts **Prometheus** i **Loki**, i el dashboard **Xarxes Avançades · Pràctica 2** (`/d/xxaa2`). Inclou rèpliques disponibles, dependències, peticions, latència p95, CPU, memòria, disponibilitat i peticions de Nginx, i dos panells de logs.

Prometheus consulta els targets cada 10 s. cAdvisor llegeix els comptadors reals dels contenidors; no es generen valors simulats. La CPU es representa com a percentatge d'un nucli: pot superar 100% si un contenidor utilitza més d'un nucli. La memòria es mostra en bytes i s'alerta en relació amb el límit assignat. cAdvisor té accés privilegiat de lectura a l'estat del host per obtenir aquestes mètriques; aquest accés es reserva al laboratori. Les mètriques es filtren per l'etiqueta de l'entorn.

El recorregut dels logs és:

```text
stdout/stderr → driver json-file de Docker → Alloy → Loki → Grafana
```

La web genera JSON amb ruta, mètode, codi HTTP, durada, entorn, rèplica i identificador de petició. No registra el text de les notes ni contrasenyes. Els noms de ruta normalitzats eviten etiquetes de mètriques diferents per cada URL desconeguda. Nginx i els altres serveis també aporten els seus logs.

Alloy descobreix els contenidors amb etiquetes `xxaa.project=practica2` i `xxaa.environment`. Accedeix a Docker a través d'un proxy que permet lectures i bloqueja `POST`; el socket no és accessible a la web. El proxy pot llegir metadades del daemon: el filtre d'entorn d'Alloy organitza la recollida, no és una frontera de seguretat entre administradors del host.

Consultes a **Explore → Loki**:

```logql
{environment="prod"}
{environment="prod", service="web"} | json
{environment="prod", service="web"} | json | status >= 500
{environment="prod", service="lb"}
```

### Autogestió i límits

- Docker rota els fitxers: 10 MB per fitxer i 3 fitxers per contenidor.
- El mode `non-blocking`, amb buffer de 4 MB, evita bloquejar l'aplicació per la sortida de logs. Un buffer saturat pot descartar missatges.
- Alloy conserva la posició de lectura en un volum; pot recuperar logs encara disponibles al daemon després d'una aturada. Una aturada llarga combinada amb rotació pot perdre logs antics.
- Loki usa TSDB i un compactador amb retenció de 168 h, índex diari i retard d'eliminació de 2 h. L'esborrat és asíncron; 7 dies no és un límit instantani exacte ni una quota de disc.
- Prometheus conserva fins a 7 dies o aproximadament 512 MB de blocs. Els directoris temporals i el WAL poden afegir ocupació.
- Mailpit conserva les 100 entrades més recents en el seu volum.

## Alertes i demostració SMTP

El recorregut és `Prometheus → Alertmanager → Mailpit:1025 → bústia web`. El servidor SMTP no publica el port 1025 al host i no retransmet a Internet. STARTTLS està desactivat només en aquesta connexió de laboratori entre contenidors. Aquesta captura local no requereix cap secret SMTP. Amb `smtp_enabled = true`, Alertmanager envia una segona còpia directament a Gmail, amb STARTTLS obligatori i verificació del certificat.

| Regla | Llindar per defecte | Persistència |
| --- | --- | --- |
| `WebReplicaDown` | `up{job="web"} == 0` | 1 min |
| `InsufficientWebReplicas` | Menys de 2 a dev o 3 a prod | 1 min |
| `DependencyDown` | `web_dependency_up == 0` | 1 min |
| `NginxDown` | `nginx_up == 0` | 1 min |
| `TargetDown` | Un altre target no respon | 1 min |
| `ContainerHighCPU` | Més de 80% d'un nucli, mitjana de 2 min | 1 min |
| `ContainerHighMemory` | Més de 85% del límit de memòria | 1 min |
| `HighHTTPErrorRate` | Més de 10% de respostes 5xx i almenys 10 peticions en 2 min | 1 min |

Els llindars i `alert_for` es poden modificar als `terraform.tfvars`; després s'apliquen amb `make up`. Alertmanager agrupa per nom d'alerta i entorn, espera 10 s inicials, agrupa canvis durant 30 s, repeteix cada 4 h i envia notificació de resolució. A causa dels intervals, superar un llindar no produeix un correu instantani.

```bash
make test-alert
```

La prova atura **una** rèplica de prod, espera el pas a `firing`, comprova l'arribada d'un **nou** correu `WebReplicaDown`, recupera la rèplica i comprova el correu `RESOLVED`. Obre alhora http://127.0.0.1:9094 i http://127.0.0.1:8026. Es generen missatges reals via SMTP, capturats localment amb el destinatari acordat.

Si Prometheus o Alertmanager moren, no es garanteixen avisos. No hem afegit un vigilant extern perquè s'ha acceptat que la monitorització no tengui alta disponibilitat. La web ha de continuar funcionant igualment.

### Activar el correu real amb Gmail

1. Activa la verificació en dos passos al compte Google i crea una [contrasenya d'aplicació](https://support.google.com/mail/answer/185833) per a «Alertmanager XXAA2». No empris la contrasenya habitual ni la comparteixis al xat.
2. Executa des d'un terminal interactiu:

```bash
make smtp-setup ENV=prod
```

L'ordre demana el compte i la clau sense mostrar-la, comprova STARTTLS i l'autenticació amb Google i, només si funcionen, actualitza `infra/environments/prod/secrets.auto.tfvars.json` amb permisos 600. Conserva els secrets existents. No envia correus ni aplica Terraform. Usa `ENV=all` per configurar els dos entorns.

3. Amb els serveis en marxa, revisa i aplica:

```bash
make start ENV=prod
terraform -chdir=infra/environments/prod plan
terraform -chdir=infra/environments/prod apply
make test-alert
```

El canvi de configuració pot recrear Alertmanager. Les alertes actives poden enviar correus quan s'apliqui. Comprova els missatges FIRING i RESOLVED a Gmail, inclosa la carpeta de correu brossa. El test automàtic verifica Mailpit; no consulta Gmail i no acredita per si mateix l'entrega externa.

La clau es guarda dins `secrets.smtp`; l'usuari a `smtp_username` i l'activació a `smtp_enabled`. El fitxer local està exclòs de Git, del context Docker i del ZIP. Com els altres secrets carregats per Terraform, la clau també queda a l'estat local i a la configuració del contenidor: no comparteixis estats ni plans desats. El paquet comprova que les claus no s'hagin filtrat als fitxers lliurables.

Per tornar a la captura exclusivament local, posa `"smtp_enabled": false` al fitxer local de secrets de l'entorn i aplica Terraform. Pots revocar la contrasenya d'aplicació al compte Google si ja no la necessites.

## Automatització i proves

Les ordres Docker del Makefile i dels scripts passen `--host unix:///var/run/docker.sock` per connectar amb el mateix motor local que Terraform. El Makefile no defineix ni exporta variables Docker i no modifica el context global. Per a ordres Docker manuals, usa també `docker --host unix:///var/run/docker.sock ...`. Si el terminal exporta `DOCKER_CONTEXT`, executa `unset DOCKER_CONTEXT` abans de Make o Terraform: el provider dona prioritat a aquesta variable sobre el `host` de `versions.tf`, i el valor `default` pot provocar `Error loading Docker context 'default': context 'default' not found`. No cal fer-ho quan la variable ja no està definida.

El `Makefile` executa directament Terraform i les ordres Docker de gestió: `init`, `plan`, `up`, `status`, `stop`, `start`, `down` i `unit`. `ENV=all` recorre primer dev i després prod; `ENV=dev` o `ENV=prod` selecciona un sol entorn. Si una ordre falla, l’execució s’atura. `make -n up` mostra les ordres sense desplegar. `init`, `plan` i `up` no criden el preparador Python: abans del primer `plan` o `up`, executa `make setup` (o `make setup ENV=dev` per preparar només dev). Els plans i desplegaments posteriors reutilitzen els fitxers de secrets existents.

`scripts/lab.py` prepara secrets locals i SMTP: generar secrets aleatoris en JSON amb permisos 0600, mostrar les credencials, verificar i desar la configuració SMTP, i passar les credencials de MinIO al contenidor temporal de seed sense incloure la contrasenya als arguments de l’ordre. Les proves HTTP/S3 i l’empaquetat conserven els seus scripts Python perquè processen respostes, comproven resultats i verifiquen fitxers. Terraform continua definint la infraestructura; el Makefile n’executa les operacions.

Després de `make stop`, usa `make start` per recuperar els mateixos contenidors. `make up` aplica també canvis de configuració i pot recrear recursos. Abans de treballar, comprova `docker --host unix:///var/run/docker.sock info`: aquesta pràctica necessita que el motor local respongui al mateix socket fixat a Terraform.

| Ordre | Acció |
| --- | --- |
| `make setup` | Genera secrets locals, conservant els existents. |
| `make init` / `make plan` | Inicialitza / mostra el pla dels dos entorns. |
| `make up` / `make up-dev` / `make up-prod` | Aplica la infraestructura. |
| `make status` | Mostra els contenidors dels dos entorns. |
| `make stop ENV=dev` / `make start ENV=dev` | Atura / arrenca sense eliminar. |
| `make down ENV=dev` | Retira els contenidors amb un destroy dirigit de Terraform; conserva dades, xarxes i imatges. |
| `make validate` | Format i validació dels dos desplegaments. |
| `make unit ENV=prod` | Proves unitàries dins la imatge. |
| `make test` | HTTP, balanceig, aïllament, Redis, MinIO, mètriques i consulta de logs a través de Grafana. |
| `make test-nginx` | Força una IP nova a una web i comprova la resolució DNS sense recarregar Nginx; distingeix `nginx_up` de `up` de l’exporter. |
| `make test-ha` | Caiguda d'una rèplica prod, reinici automàtic, dev sense reinici i Redis degradat. |
| `make test-persistence` | Recrea PostgreSQL i MinIO de prod; comprova una nota per SQL i un objecte únic via S3. |
| `make test-monitoring` | Atura tota la monitorització de cada entorn i comprova que la web i les dades continuen. |
| `make test-alert` | Alerta SMTP i notificació de resolució a Mailpit. |
| `make credentials` | Mostra credencials d'accés localment. |
| `make package` | Genera i comprova `dist/XXAA_2.zip`, amb manifest de hashes i historial de commits. |

Les proves d'integració escriuen notes identificables i poden interrompre temporalment components del laboratori; restauren els contenidors aturats amb blocs `finally`. La prova `test-nginx` reserva temporalment una IP amb un contenidor auxiliar que elimina en acabar. No executis alhora dues proves de fallades ni un `apply`. Si s'interromp el procés de prova amb una terminació forçada, usa `make start` i `make up`.

**Resultats reals i captures:** [docs/resultats.md](docs/resultats.md). Les sortides datades són a `docs/evidencies/`. [Guió de defensa de 10–15 minuts](docs/defensa.md) i [guia d’estudi de tot el projecte](docs/estudi.md).

## Fitxers i decisions de Terraform

```text
app/                         Flask, API, HTML i UI
assets/                      Objectes que es carreguen a MinIO
config/                      Dashboard Grafana i Dockerfile MinIO
db/init.sh                   Usuari limitat i esquema PostgreSQL
infra/environments/dev/      Recursos i serveis de dev, 2 webs, sense Redis
infra/environments/prod/     Recursos i serveis de prod, 3 webs i Redis
infra/modules/<servei>/      Mòduls específics, variables, outputs i plantilles pròpies
Makefile                     Ordres Terraform i Docker, selecció dev/prod
scripts/                     Secrets, seed, proves i empaquetat
tests/                       Proves unitàries de l'aplicació
docs/                        Resultats, evidències i defensa
```

S'empren **dos roots Terraform independents**, `dev` i `prod`. Cadascun declara directament les imatges, xarxes, volums i serveis a `main.tf`, i la monitorització a `monitoring.tf`. No hi ha cap mòdul intermedi `environment`. Els noms d'entorn, el nombre de rèpliques, els ports i les polítiques de reinici són explícits a cada directori; Redis només es declara a prod. Els `.tfvars` públics contenen els llindars i el destinatari de les alertes, i els secrets continuen en fitxers locals separats.

Cada servei té un mòdul específic reutilitzable: `postgresql`, `redis`, `minio`, `web`, `nginx`, `prometheus`, `grafana`, `loki`, `alloy`, `alertmanager`, `mailpit`, `cadvisor`, `socket_proxy` i `nginx_exporter`. Cadascun inclou `main.tf`, `variables.tf`, `outputs.tf`, `versions.tf`, `moved.tf` i `README.md`; les plantilles pròpies viuen al seu directori `templates/`. No depenen d’un mòdul genèric `service` ni de rutes cap als entorns.

Els entorns componen els serveis: passen imatges, xarxes, volums existents, ports i secrets. Els mòduls defineixen com funciona cada servei, inclosos els arguments d’arrencada, els fitxers de configuració, els muntatges i els healthchecks. Les imatges, les xarxes i els volums queden al root per conservar-ne el cicle de vida independent dels contenidors; `make down` continua preservant les dades.

El recurs intern té el nom del servei: per exemple `module.nginx.docker_container.nginx` o `module.postgresql.docker_container.postgresql`. Els noms Docker (`xxaa2-prod-lb`, `xxaa2-prod-db`, etc.) i les etiquetes de mètriques i logs es conserven. El codi de l’aplicació, l’esquema SQL i el dashboard els aporta el consumidor quan correspon. Hi ha una guia de reutilització a [infra/modules/README.md](infra/modules/README.md).

Cada root conserva el seu estat: aixecar prod no substitueix dev. Els fitxers `moved.tf` registren la migració de les adreces antigues, per exemple de `module.environment.module.lb` a `module.lb` i després a `module.nginx`. Permeten actualitzar un desplegament anterior sense destruir els seus recursos i no creen cap servei addicional. En una instal·lació nova no tenen cap recurs antic per moure.

Un canvi de configuració que obliga a recrear contenidors pot provocar una interrupció durant `apply`: aquest laboratori no implementa desplegaments progressius.

Els contenidors, xarxes, volums i imatges són recursos del provider Docker. L'únic `local-exec` inicialitza els objectes de MinIO amb un contenidor temporal; no hi ha un Compose alternatiu gestionant la mateixa infraestructura. El hash de les fonts activa la reconstrucció de la imatge web. Els volums tenen `prevent_destroy=true`: un `terraform destroy` complet queda bloquejat fins que es retira expressament la protecció.

`make down` usa destinacions concretes per retirar només els mòduls de contenidors. Terraform mostra l'avís de targeting, esperat per aquesta operació de manteniment. Després de `make up`, comprova `make plan`. Per eliminar també dades cal una decisió explícita, còpia prèvia i retirada conscient de `prevent_destroy`; no s'inclou una ordre de neteja global de Docker.

## Secrets, límits i entrega

Els fitxers `secrets.auto.tfvars.json` són locals, tenen mode 600 i estan exclosos de Git, del context Docker i del ZIP. Terraform pot desar valors sensibles al seu estat; per això també s'exclouen `*.tfstate*`, plans i `.terraform/`. Canviar una contrasenya al fitxer no canvia automàticament els rols d'una base de dades ja inicialitzada: s'ha de fer una rotació coordinada.

La web s'executa amb UID 10001, arrel de només lectura, `/tmp` temporal i `no-new-privileges`. Tots els contenidors tenen límit de memòria. Els volums preserven dades quan es recrea un contenidor, però no substitueixen còpies de seguretat ni una segona màquina. El laboratori no configura TLS públic ni autenticació d'usuaris a l'aplicació de notes.

El ZIP conté fonts, configuració pública, proves i evidències; exclou secrets, estats, volums, entorns virtuals i els PDF originals dels enunciats. `scripts/package.py` comprova que cap dels secrets locals aparegui en els fitxers inclosos. Els PDF de referència es conserven només localment a `docs/enunciats/`.

El repositori [Projecte2_XXAA](https://github.com/JoanGelabert5/Projecte2_XXAA) és públic, verificat el 29 de novembre de 2026, i conserva els commits reals de desenvolupament. El README és la portada. El ZIP per al campus és `dist/XXAA_2.zip`; s’ha de regenerar després de canviar fonts o documentació amb `make package`. **La pujada al campus l’ha de completar l’alumne**; no s’ha efectuat des d’aquest projecte. Data indicada a l’enunciat: 29 de novembre; exposició 30 de novembre / 1 de desembre.

### Declaració d'ús d'IA

Eina: OpenAI Codex, assistent basat en GPT-6. Ús: interpretació dels requisits, adaptació de la pràctica 1, Terraform, instrumentació, scripts, proves i documentació. Les evidències indiquen què s'ha executat realment. L'alumne ha de comprendre els fitxers i poder reproduir i explicar la demostració.

### Referències

- [Provider Docker: contenidors](https://registry.terraform.io/providers/kreuzwerker/docker/4.6.0/docs/resources/container).
- [Nginx: upstreams, round-robin i resolució DNS](https://nginx.org/en/docs/http/ngx_http_upstream_module.html), [reintents del proxy](https://nginx.org/en/docs/http/ngx_http_proxy_module.html#proxy_next_upstream) i [exporter oficial Prometheus](https://github.com/nginx/nginx-prometheus-exporter).
- [Prometheus: configuració d'Alertmanager i email](https://prometheus.io/docs/alerting/latest/configuration/).
- [cAdvisor: mètriques de contenidors](https://github.com/google/cadvisor).
- [Alloy: descoberta Docker](https://grafana.com/docs/alloy/latest/reference/components/discovery/discovery.docker/) i [lectura de logs](https://grafana.com/docs/alloy/latest/reference/components/loki/loki.source.docker/).
- [Loki: retenció amb el compactador](https://grafana.com/docs/loki/latest/operations/storage/retention/).
- [Docker: rotació JSON](https://docs.docker.com/engine/logging/drivers/json-file/) i [mode de lliurament de logs](https://docs.docker.com/engine/logging/configure/).
- [Mailpit: SMTP, captura i API](https://mailpit.axllent.org/docs/).
- [MinIO: codi font i construcció](https://github.com/minio/minio) i [release usada](https://github.com/minio/minio/releases/tag/RELEASE.2025-10-15T17-29-55Z).
