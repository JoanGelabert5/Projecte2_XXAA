# Guió de defensa · 12–15 minuts

Les ordres parteixen de `~/Escritorio/XXAA_2`. Si el terminal no troba Make, executa `export PATH="$HOME/.local/bin:$PATH"`. El Makefile usa el context Docker `default`; per a les ordres Docker manuals, selecciona primer `docker context use default`. Mostra només les dades necessàries; no obris els secrets ni l'estat Terraform en una pantalla compartida.

## 1. Què hem migrat a Terraform? (1 min)

«Partim de les notes de la pràctica 1. Terraform crea xarxes, volums, imatges i contenidors. Tenim dos roots independents que declaren directament els serveis i reutilitzen mòduls específics per servei; aixecar prod no substitueix dev.»

```bash
make status
```

Mostra `infra/environments/dev/main.tf`, `infra/environments/prod/main.tf`, els seus `monitoring.tf` i `infra/modules/minio/main.tf`, `variables.tf`, `outputs.tf` i `versions.tf`. Dev declara dues webs i prod tres més Redis. Ports i reinicis són explícits; els `.tfvars` públics només ajusten alertes. Explica com el root passa les xarxes, el volum i les credencials al mòdul MinIO, i com un tercer pot reutilitzar-lo. Les plantilles pròpies de cada servei viuen al seu mòdul. Explica recursos, outputs i els dos estats. `moved.tf` documenta la migració d’adreces i no crea contenidors. El `.tfvars` públic no conté contrasenyes.

## 2. Balancejador i política (2 min)

Obre les dues webs, ports 8080 i 8081. Mostra entorn, rèplica que ha servit l'HTML i botó per fer una altra petició.

«Nginx usa detecció passiva de fallades, resol els noms de Docker i exposa comptadors a stub_status. Un exporter oficial els tradueix per a Prometheus. El healthcheck Docker consulta /ready, però Nginx no fa sondes actives a aquesta ruta. Round-robin reparteix entre rèpliques equivalents que processen peticions curtes. No necessitam sessions persistents: l'estat es comparteix en serveis externs. Least-connections seria útil amb connexions llargues o durades molt desiguals.»

```bash
for i in $(seq 1 9); do curl -fsS http://127.0.0.1:8081/api/instance; done
```

La comprovació quantitativa és `make test`; les peticions automàtiques de la UI també consumeixen torns de round-robin.

## 3. Dades, caché i objectes compartits (2 min)

Crea una nota a cada web. Les dades no s'han de barrejar. A prod, consulta les notes diverses vegades i mostra l'origen Redis. A dev no hi ha Redis, tal com s'havia definit a la pràctica 1.

```bash
docker exec xxaa2-prod-redis redis-cli DEL notes:list
curl -fsS http://127.0.0.1:8081/api/notes
curl -fsS http://127.0.0.1:8081/api/notes
curl -i http://127.0.0.1:8081/assets/guia.txt
```

«El primer GET retorna `miss` i el següent `hit`. Crear una nota invalida la còpia. MinIO és un altre tipus d'emmagatzematge: objectes i fitxers estàtics, amb un bucket per entorn. La web hi llegeix el banner i aquesta guia, i ho evidencia amb `X-Asset-Store: minio`.»

El CLI Redis obté l'autenticació de l'entorn del contenidor; no cal escriure contrasenyes a l'ordre.

## 4. CPU, memòria i logs (3 min)

Obre Grafana prod al port 3001 i el dashboard `/d/xxaa2`. Mostra els gràfics de CPU i memòria per contenidor, les peticions per rèplica, la latència i els panells Nginx del final. Hi ha 30 contenidors: els dos exporters tradueixen stub_status al format Prometheus.

«cAdvisor obté CPU i memòria de Docker/cgroups. Prometheus recull els valors cada 10 segons. La CPU és percentatge d'un nucli i la memòria està limitada per contenidor.»

Al panell de logs o a Explore, font Loki:

```logql
{environment="prod", service="web"} | json
```

Fes una consulta a la web i cerca el `request_id`. Mostra també logs d'Nginx:

```logql
{environment="prod", service="lb"}
```

«Els logs són generats pels serveis. Alloy els descobreix per etiquetes i els envia a Loki. Grafana consulta Loki. Docker rota 3 fitxers de 10 MB i Loki aplica retenció de 7 dies. Els buffers tenen límits: no es promet recuperar missatges que ja han estat descartats.»

## 5. Tolerància a fallades i alertes SMTP (3 min)

Obre Mailpit prod, port 8026, i Alertmanager, port 9094. Deixa la web oberta.

```bash
make test-alert
```

Mentre espera el minut del llindar, continua fent peticions a la web: les altres rèpliques responen. Mostra l'alerta `WebReplicaDown`, el correu `FIRING` i, després de la recuperació, el correu `RESOLVED`.

«El llindar és una mètrica real: `up == 0` durant un minut. Prometheus avalua la regla, Alertmanager agrupa i envia per SMTP, i Mailpit captura el correu. El destinatari és joangelabert5@gmail.com, i la captura de Mailpit acredita l'entrega local. Si hem activat Gmail, mostram també FIRING i RESOLVED a la bústia real.»

La prova completa de tolerància de la web és:

```bash
make test-ha
```

«A prod aturam una rèplica i les altres responen. Si finalitza el procés de la web, Docker el reinicia. `docker stop` és una aturada administrativa i es respecta. Un healthcheck no reinicia tot sol el contenidor.»

No executar aquesta prova al mateix temps que `test-alert`.

## 6. Persistència i independència de la monitorització (2 min)

Mostra els resultats guardats o, si hi ha temps:

```bash
make test-persistence
make test-monitoring
```

«La primera prova canvia l'ID del contenidor PostgreSQL, conserva el volum i verifica la nota per SQL directe. També recrea MinIO i comprova que un objecte únic continua al bucket; aquest objecte no el genera la inicialització. La segona atura tota la monitorització, inclòs l’exporter Nginx, als dos entorns, i comprova que la web continua. Quan la monitorització és fora de servei no garantim nous avisos.»

## Preguntes que has de poder respondre

- **Imatge, contenidor i volum?** La imatge és la plantilla; el contenidor és el procés aïllat; el volum conserva dades fora del seu sistema de fitxers efímer.
- **Per què dos estats?** Dev i prod tenen cicles de vida independents i han de coexistir. Els mòduls reutilitzen codi, no comparteixen dades.
- **Què hi ha a MinIO?** Objectes estàtics consumits per totes les rèpliques de l'entorn. Les notes són a PostgreSQL i la còpia temporal a Redis.
- **Què passa si cau Redis?** `/status` ho indica, però `/ready` continua bé si PostgreSQL funciona. La llista de notes es pot llegir directament de la base.
- **I si cau MinIO?** Fallen els recursos estàtics que en depenen i l'estat ho mostra; la web continua informant i les notes poden funcionar.
- **Hi ha alta disponibilitat completa?** No: es toleren fallades de rèpliques web; hi ha un sol balancejador, base, MinIO i host. No simulam diverses màquines.
- **Es pot perdre un log?** Sí, si els buffers se saturen o si una aturada dura més que la retenció local. La web no ha de quedar bloquejada pels logs.
- **Com sap el test que el correu és nou?** Compara IDs de Mailpit abans de provocar l'alerta i exigeix un nou missatge de la regla; repeteix la comprovació per a la resolució.
- **Per què no s'elimina el volum amb `down`?** Protegim les dades amb `prevent_destroy`; `down` retira contenidors de forma dirigida. `up` els recrea sobre els volums conservats.
- **On són les credencials?** Als fitxers locals exclosos de Git. L'estat Terraform també pot contenir secrets i queda exclòs.
- **Què hem verificat de debò?** Mostra les evidències datades. La configuració de retenció no equival a haver esperat set dies ni una captura SMTP prova entrega a Gmail.

## Detalls específics de Nginx

- `upstream web_backends` defineix els servidors; sense `least_conn`, `ip_hash` ni un altre mètode, Nginx aplica round-robin amb pesos iguals.
- `max_fails=1 fail_timeout=5s` fa detecció passiva. Una petició real detecta la fallada; no hi ha sondes actives de Nginx a `/ready`.
- La zona compartida conserva estat entre workers. El resolver Docker i `resolve` actualitzen IPs sense una recàrrega manual.
- `proxy_next_upstream error timeout` permet un altre intent segons les condicions del proxy. `non_idempotent` no està activat: un POST ja enviat no es repeteix en un altre backend. Una petició en curs encara pot fallar.
- El Docker healthcheck de Nginx consulta `/health` al port intern 8082. L'exporter consulta `/stub_status`. Els ports 8082 i 9113 no es publiquen al host.
- `up{job="nginx"}` indica si Prometheus arriba a l'exporter; `nginx_up` indica si l'exporter arriba a Nginx. Una regla específica vigila el segon valor.

```bash
make test-nginx
```

Aquesta prova recrea una rèplica amb una IP diferent i comprova que Nginx hi torna a enviar peticions sense reiniciar el balancejador. Després atura breument Nginx per verificar `nginx_up=0` amb l'exporter encara UP, i el restaura. Executa-la separada de les altres proves de fallades.
