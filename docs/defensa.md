# Presentació de Projecte2_XXAA en 10–15 minuts

Objectiu: demostrar la infraestructura definida amb Terraform, els dos entorns, el balanceig, les dades compartides, les mètriques, els logs i una alerta real. L'enunciat de referència és **Pràctica 2 - Infraestructure as Code-1.pdf**. El contingut per estudiar és a [estudi.md](estudi.md).

El recorregut està pensat per a **13–14 minuts**, amb les imatges ja construïdes. Inclou `destroy → plan → apply` a dev amb persistència i una caiguda controlada de rèplica a prod. La primera construcció de MinIO i les descàrregues es fan abans de presentar. L’assaig del 29/11 va completar el cicle de dev i les verificacions en 32,9 segons; el temps reservat inclou l’explicació i la lectura de les sortides.

## Preparació abans de començar el cronòmetre

Executa a la carpeta del projecte:

```bash
cd ~/Escritorio/XXAA_2
export PATH="$HOME/.local/bin:$PATH"
unset DOCKER_CONTEXT DOCKER_HOST
make setup
make up
make validate
make test
make status
```

Comprova que hi ha 30 contenidors en marxa, que la prova acaba en PASS i que Prometheus de prod mostra tres webs disponibles. Si els contenidors només estaven aturats i no has canviat configuració, `make start` els arrenca de nou. No executis proves de fallades durant la presentació d'un altre apartat.

Obre aquestes pestanyes abans de projectar; inicia sessió a Grafana i MinIO amb les credencials de `make credentials`, sense mostrar-les al públic:

| Pestanya | URL |
| --- | --- |
| Web dev | http://127.0.0.1:8080 |
| Web prod | http://127.0.0.1:8081 |
| Dashboard Grafana prod | http://127.0.0.1:3001/d/xxaa2 |
| Prometheus prod | http://127.0.0.1:9091 |
| Alertmanager prod | http://127.0.0.1:9094 |
| Mailpit prod | http://127.0.0.1:8026 |
| MinIO prod | http://127.0.0.1:9101 |
| GitHub | https://github.com/JoanGelabert5/Projecte2_XXAA |

A Grafana selecciona els darrers 15 minuts. A Mailpit identifica els missatges antics per distingir els de la nova demostració. Si vols ensenyar Gmail, deixa preparada només la conversa d'alertes. No obris secrets, estats Terraform ni configuracions completes de contenidors.

## Repartiment del temps

| Minuts | Acció | Què queda demostrat |
| --- | --- | --- |
| 0:00–1:15 | Objectiu, diagrama i estructura | Dos entorns i mòduls reutilitzables |
| 1:15–4:30 | Nota dev, destroy dirigit, plan, apply i lectura | Cicle Terraform i persistència |
| 4:30–6:00 | UI, rèpliques, caché i MinIO | Balanceig i serveis compartits |
| 6:00–6:30 | Aturar una rèplica prod i fer peticions | Continuïtat de servei i inici de l'alerta |
| 6:30–8:15 | Prometheus i Grafana | Estat, CPU i memòria mentre madura l'alerta |
| 8:15–9:30 | Consultar i correlacionar logs | Centralització real |
| 9:30–11:15 | Mostrar FIRING, recuperar i mostrar RESOLVED | Avís i recuperació |
| 11:15–13:30 | Evidències, GitHub i conclusions tècniques | Proves, límits i lliurables |

Els temps de recreació depenen de l'ordinador. Si el desplegament triga, explica la composició dels mòduls mentre s'executa. Per acostar-te a 10 minuts, abrevia l'explicació de carpetes i els resultats històrics; conserva la demostració de l'alerta i la lectura de la nota persistent.

## 1. Objectiu i arquitectura

**Mostra:** diagrama del README, `infra/environments/` i `infra/modules/`.

**Digues:** «Terraform gestiona imatges, xarxes, volums i contenidors amb el provider Docker. Dev i prod tenen estats separats i funcionen alhora. Dev té dues webs; prod, tres i Redis. Cada servei té un mòdul reutilitzable.»

```bash
make status
```

Obre `infra/environments/prod/main.tf`, el bloc `module "minio"` i `infra/modules/minio/main.tf`. Explica només la separació: l'entorn passa imatge, xarxa, volum, port i credencial; el mòdul crea i configura el contenidor. Mostra `terraform.tfvars` amb els llindars d'alertes.

## 2. Destroy, plan, apply i persistència a dev

Fes tot aquest apartat a **la mateixa terminal**, perquè les variables conservin els seus valors. Usa dev per mantenir prod disponible.

**Crea una nota única i guarda l'ID de PostgreSQL:**

```bash
NOTA_DEMO="Defensa-$(date +%s)"
curl -fsS -H 'Content-Type: application/json' \
  -d "{\"content\":\"$NOTA_DEMO\"}" http://127.0.0.1:8080/api/notes
ID_DB_ABANS=$(docker --host unix:///var/run/docker.sock inspect \
  --format '{{.Id}}' xxaa2-dev-db)
echo "$NOTA_DEMO"
echo "$ID_DB_ABANS"
```

**Mostra l'ordre que executa Make i retira els contenidors de dev:**

```bash
make -n down ENV=dev
make down ENV=dev
```

**Digues:** «Això executa `terraform destroy` amb destinacions als mòduls de servei. Retira els contenidors i conserva els volums, les xarxes i les imatges. No és una destrucció completa de totes les dades.»

```bash
docker --host unix:///var/run/docker.sock volume ls \
  --filter label=xxaa.environment=dev
curl -fsS http://127.0.0.1:8081/status
```

**Resultat esperat:** els volums de dev continuen existint i prod respon. L'avís de Terraform sobre `-target` és esperat en aquesta operació concreta.

**Planifica i aplica de nou:**

```bash
terraform -chdir=infra/environments/dev plan
terraform -chdir=infra/environments/dev apply
```

Revisa el resum d'`apply` i escriu `yes`. En l’assaig, el pla recreava 15 recursos: els 14 contenidors retirats i el recurs d’inicialització MinIO. Els volums existents s'han de conservar. No executis cap `apply` si inesperadament proposa eliminar dades.

**Demostra el canvi de contenidor i la conservació de la nota:**

```bash
ID_DB_DESPRES=$(docker --host unix:///var/run/docker.sock inspect \
  --format '{{.Id}}' xxaa2-dev-db)
test "$ID_DB_ABANS" != "$ID_DB_DESPRES" && echo 'PASS: contenidor nou'
docker --host unix:///var/run/docker.sock exec xxaa2-dev-db sh -c \
  'PGPASSWORD="$DB_PASSWORD" psql -h 127.0.0.1 -U "$DB_USER" -d "$POSTGRES_DB" -At -c "SELECT content FROM notes ORDER BY id DESC LIMIT 100"' \
  | grep -Fx "$NOTA_DEMO"
terraform -chdir=infra/environments/dev plan
```

**Resultat esperat:** `PASS: contenidor nou`, apareix la mateixa nota i el pla final diu `No changes`. Obre també la web dev per veure la nota. La consulta SQL directa evita confondre persistència amb una còpia de caché.

**Punt que has de saber explicar:** `prevent_destroy` protegeix els volums. Un `terraform destroy` complet queda bloquejat expressament; per això la demostració fa un destroy dirigit. No retiris aquesta protecció durant la defensa.

## 3. UI, balanceig, caché i MinIO

Mostra les dues webs i la rèplica que ha servit l'HTML. Prem el botó per fer una nova petició. Després:

```bash
for i in $(seq 1 6); do curl -fsS http://127.0.0.1:8080/api/instance; echo; done
for i in $(seq 1 9); do curl -fsS http://127.0.0.1:8081/api/instance; echo; done
```

**Digues:** «Nginx usa round-robin perquè les rèpliques són equivalents i les peticions són curtes. No necessitam afinitat: les notes són a PostgreSQL i els objectes a MinIO. Les consultes automàtiques de la UI també passen pel balancejador.»

```bash
docker --host unix:///var/run/docker.sock exec xxaa2-prod-redis redis-cli DEL notes:list
curl -fsS http://127.0.0.1:8081/api/notes
curl -fsS http://127.0.0.1:8081/api/notes
curl -sS -D - -o /dev/null http://127.0.0.1:8081/assets/guia.txt
```

**Mostra:** primer `miss` des de PostgreSQL, després `hit` des de Redis; la capçalera `X-Asset-Store: minio`. Si la UI fa una lectura entre les dues ordres pot omplir la caché: tanca temporalment la pestanya prod per mostrar la seqüència aïllada i torna-la a obrir després.

Obre MinIO prod, bucket `statics`, i identifica `banner.svg` i `guia.txt`. «Les tres rèpliques consumeixen aquests mateixos objectes. Dev té un MinIO separat.»

## 4. Caiguda d'una rèplica i servei disponible

```bash
docker --host unix:///var/run/docker.sock stop xxaa2-prod-web-1
for i in $(seq 1 6); do curl -fsS http://127.0.0.1:8081/api/instance; echo; done
```

**Resultat esperat:** les respostes les serveixen les rèpliques 2 i 3. Continua amb les mètriques mentre transcorre el minut necessari per activar l'alerta.

**Digues:** «Nginx detecta errors amb trànsit real, exclou temporalment la rèplica i pot provar-ne una altra. No crea contenidors. Docker reinicia processos fallats a prod, però respecta aquest `docker stop` manual.»

No executis simultàniament `make test-alert`: aquest test també manipula la rèplica 1 i la recuperaria automàticament.

## 5. Consulta Prometheus i mostra Grafana

A Prometheus prod executa:

```promql
up{job="web"}
```

Després del següent scrape, mostra el 0 de la rèplica 1 i els 1 de les altres. Executa:

```promql
sum(up{job="web"})
```

Ha de donar 2. A continuació mostra una consulta de CPU:

```promql
100 * rate(container_cpu_usage_seconds_total{name!=""}[2m])
```

Obre Grafana i assenyala CPU, memòria i peticions per rèplica. «cAdvisor obté les mètriques, Prometheus les recull cada 10 segons i Grafana les representa. La CPU és percentatge d'un nucli; la memòria es mostra en bytes.»

Per explicar PostgreSQL i Redis, si t'ho demanen:

```promql
web_dependency_up
```

`up` mesura si es poden recollir mètriques; les dependències es comproven des de la web. No són la mateixa comprovació.

## 6. Logs reals a Grafana

Genera una petició i copia el valor de `X-Request-ID`:

```bash
curl -sS -D - -o /dev/null http://127.0.0.1:8081/api/instance
```

A Grafana → Explore → Loki, executa substituint `ID_COPIAT` pel valor real:

```logql
{environment="prod", service="web"} |= "ID_COPIAT"
{environment="prod", service="lb"} |= "ID_COPIAT"
```

Executa cada consulta per separat. Si el log encara no hi és, espera uns segons i refresca. Mostra la mateixa petició a Flask i Nginx.

**Digues:** «Els serveis escriuen logs, Docker els rota, Alloy els recull i Loki els emmagatzema. Grafana permet consultar-los. Tenim rotació local i retenció configurada de set dies.»

## 7. Alerta, correu i recuperació

Obre Alertmanager prod: mostra `WebReplicaDown`; també pot aparèixer `InsufficientWebReplicas`. Si no està activa encara, consulta a Prometheus:

```promql
ALERTS{alertname="WebReplicaDown"}
```

La condició `up == 0` ha de durar un minut; s'hi afegeixen els intervals de recollida, avaluació i agrupació. A Mailpit obre el correu FIRING **nou**, amb la data de la demostració. Si mostres Gmail, comprova també la recepció externa.

**Digues:** «Prometheus avalua la regla, Alertmanager agrupa i envia per SMTP. Mailpit captura la còpia local i, a prod, Alertmanager envia també a Gmail. Mailpit no reenvia el missatge.»

Recupera la rèplica tan bon punt hagis mostrat el correu:

```bash
docker --host unix:///var/run/docker.sock start xxaa2-prod-web-1
```

Mentre esperes la resolució, mostra els resultats de proves de l'apartat següent. Torna després a Prometheus per veure `sum(up{job="web"}) = 3` i a Mailpit per mostrar RESOLVED. Alertmanager retira les alertes resoltes: no és un historial de correus.

## 8. Proves, repositori i tancament

Mostra [resultats.md](resultats.md) i les sortides de:

- Integració: els dos entorns, SQL, Redis, MinIO, mètriques i logs.
- Persistència MinIO: objecte únic conservat després de recrear el contenidor.
- Alta disponibilitat: peticions ateses amb una web aturada i reinici del procés prod.
- Monitorització independent: web operativa amb observabilitat aturada.

Són execucions datades; no cal llançar tota la bateria dins els 15 minuts. Per executar-les fora de la presentació:

```bash
make test-ha
make test-persistence
make test-monitoring
make test-nginx
```

Mostra GitHub públic, README i historial de commits. El paquet per al campus és `dist/XXAA_2.zip`.

**Tanca amb:** «La infraestructura es pot recrear des de Terraform; els entorns estan separats; les dades persisteixen; el balancejador tolera la fallada d'una rèplica, i les mètriques i els logs permeten detectar-la i enviar un avís. És tolerància a fallades de la capa web en un sol host: no tenim redundància del host ni de tots els serveis.»

## Si alguna cosa no surt com esperes

| Símptoma | Acció |
| --- | --- |
| `context 'default' not found` | `unset DOCKER_CONTEXT DOCKER_HOST`; usa el Makefile actual i les ordres Docker amb `--host`. |
| Dev no respon després de recrear | `make status ENV=dev`; espera la salut de la web i revisa el resultat d'`apply`. No continuïs afirmant que la prova ha passat. |
| Redis mostra `hit` en la primera lectura | Una altra petició ha omplert la caché; tanca la UI prod i repeteix `DEL` i els dos GET. |
| L'alerta encara no apareix | Espera el minut més els intervals i comprova `up`/`ALERTS` a prod, ports 9091/9094. |
| No hi ha correu a Gmail | Mostra el resultat real de Mailpit i declara que l'entrega externa encara no s'ha observat en aquesta execució. |
| La rèplica queda aturada al final | `docker --host unix:///var/run/docker.sock start xxaa2-prod-web-1`. |
| La demostració s'interromp després de `down` | `make up ENV=dev`; conserva els secrets i volums originals. |

## Ordre mental per recordar la presentació

**Arquitectura → Terraform i persistència → UI i balanceig → Redis i MinIO → fallada → mètriques → logs → alerta i recuperació → evidències i GitHub.**
