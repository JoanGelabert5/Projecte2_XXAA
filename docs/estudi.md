# Guia d'estudi de Projecte2_XXAA

La pràctica desplega una aplicació de notes en dos entorns Docker amb Terraform. L'objectiu és saber explicar com es crea la infraestructura, com circulen les peticions, on es conserven les dades i com es detecten les fallades. Aquesta guia usa com a enunciat de referència únicament **Pràctica 2 - Infraestructure as Code-1.pdf**. Descriu el codi actual del projecte; el [guió de defensa](defensa.md) concreta què mostrar en 10–15 minuts.

## 1. Què has d'entendre primer

**Terraform declara l'estat desitjat; el provider Docker crea els recursos; Docker executa els contenidors.** El Makefile automatitza les ordres. Terraform no està vigilant contínuament el sistema: torna a comparar i corregir recursos quan executes `plan` i `apply`.

Dev i prod tenen estats Terraform, xarxes, volums i contenidors independents. Dev té 2 rèpliques web; prod en té 3 i incorpora Redis. Tots dos poden funcionar simultàniament. La implementació conserva la caché només a prod; el PDF la demana expressament a producció i també usa la frase general «desplegar todos los servicios» a dev. Aquesta guia descriu aquesta decisió sense convertir-la en una exigència addicional del PDF.

```mermaid
flowchart LR
    U[Navegador] --> N[Nginx]
    N --> W[Rèpliques Flask i Gunicorn]
    W --> DB[PostgreSQL: notes]
    W --> R[Redis: còpia temporal a prod]
    W --> M[MinIO: fitxers estàtics]
    C[cAdvisor] --> P[Prometheus]
    W --> P
    E[Exporter Nginx] --> P
    P --> G[Grafana: mètriques]
    P --> A[Alertmanager]
    A --> MP[Mailpit]
    A --> GM[Gmail si està configurat]
    D[Logs Docker] --> AL[Alloy]
    AL --> L[Loki]
    L --> G
```

Les fletxes de monitorització representen el flux de dades: Prometheus consulta els endpoints, i Grafana consulta Prometheus i Loki. Aquests serveis no estan en el camí necessari per servir una nota.

## 2. Mapa de tota la carpeta

| Fitxer o carpeta | Què conté i què has de saber explicar |
| --- | --- |
| `README.md` | Portada: instal·lació, arquitectura, decisions, ordres, proves i entrega. |
| `Makefile` | Executa Terraform i Docker directament. `ENV=dev`, `prod` o `all` selecciona els entorns. |
| `Dockerfile` | Construeix la imatge web amb Python, dependències, aplicació, assets, seed i tests. Executa Gunicorn com a usuari 10001. |
| `requirements.txt` | Versions de Flask, Gunicorn, clients PostgreSQL/Redis/MinIO i instrumentació Prometheus. |
| `app/__init__.py` | Crea Flask; defineix API, connexions, caché, salut, mètriques i logs. |
| `app/templates/index.html` | Estructura HTML i identificació de la rèplica que ha servit la pàgina. |
| `app/static/app.js` | Consultes de la UI, creació/lectura de notes, actualització d'estats i botó de rèplica. |
| `app/static/style.css` | Presentació visual de la web. |
| `assets/` | `banner.svg` i `guia.txt`, carregats a MinIO i consumits per la web. No són la base de dades. |
| `config/dashboard.json` | Panells i consultes de Grafana, provisionats automàticament. |
| `config/minio.Dockerfile` | Construcció de MinIO des d'un tag de codi font fixat, amb diverses etapes. |
| `db/init.sh` | Crea taula `notes`, usuari de l'aplicació i permisos SQL quan el volum PostgreSQL és nou. |
| `infra/environments/dev/` | Root Terraform de dev: composició concreta dels serveis i estat propi. |
| `infra/environments/prod/` | Root de prod: tercera rèplica, Redis i polítiques de reinici. |
| `infra/modules/` | 14 mòduls reutilitzables per servei; cada consumidor els passa la seva configuració. |
| `scripts/lab.py` | Generació de secrets, credencials locals, configuració SMTP i llançament del seed MinIO. |
| `scripts/seed_storage.py` | Crea el bucket `statics` si falta, defineix lectura d'objectes i carrega els assets. |
| `scripts/verify.py` | Proves d'integració, fallades, persistència, alertes i Nginx; desa sortides datades. |
| `scripts/package.py` | Genera el ZIP, exclou secrets/estats i afegeix manifest SHA-256 i historial Git. |
| `scripts/capture.mjs` | Eina auxiliar de captures amb Playwright; no intervé en `make up`. Requereix dependències addicionals i selectors coherents amb el dashboard. |
| `tests/test_app.py` | 20 proves unitàries amb dependències simulades. Comproven comportaments de l'aplicació, no un desplegament real. |
| `docs/resultats.md` | Resultats vigents, amb enllaços a sortides i captures. |
| `docs/defensa.md` | Seqüència cronometrada de la presentació. |
| `docs/evidencies/` | Sortides de proves i captures. Cada data acredita una execució concreta. |
| `docs/resultats-haproxy.md` i `docs/evidencies/haproxy/` | Historial de la versió anterior; la versió actual usa Nginx. |
| `docs/enunciats/` | Referències locals excloses del lliurament; aquesta revisió només usa el PDF de la pràctica 2. |
| `dist/XXAA_2.zip` | Paquet per al campus; es regenera després dels canvis. |
| `.git/` | Historial i metadades del repositori. No forma part del ZIP. |
| `.gitignore` | Evita versionar secrets, estats Terraform, plans, dependències locals i ZIP. |
| `.dockerignore` | Evita enviar secrets, estats, Git i documentació al context de construcció Docker. |

Les carpetes `.agents`, `.codex` o `.aws`, si l'entorn de treball les mostra, no formen part del desplegament ni del paquet permès per `package.py`.

## 3. Com llegir Terraform

L'ordre recomanat és `prod/main.tf` → un bloc `module` → `modules/<servei>/main.tf` → la seva plantilla. Després llegeix `prod/monitoring.tf` i compara amb dev.

| Fitxer dins un entorn | Funció |
| --- | --- |
| `main.tf` | Imatges, xarxes, volums, serveis principals i inicialització MinIO. |
| `monitoring.tf` | Composa Prometheus, Grafana, Loki, Alloy, Alertmanager i auxiliars. Forma part del mateix root. |
| `variables.tf` | Declara tipus, defaults i entrades sensibles. |
| `terraform.tfvars` | Assigna llindars i destinatari d'alertes d'aquest entorn. Ara els dos fitxers públics tenen els mateixos valors. |
| `versions.tf` | Fixa versions admeses i provider Docker 4.6.0; apunta al socket local. |
| `outputs.tf` | Retorna URLs útils. Un output no publica un port ni comprova la salut. |
| `moved.tf` | Mapeja adreces Terraform antigues a noves sense recrear el recurs per un simple canvi de nom. |
| `.terraform.lock.hcl` | Versió seleccionada del provider i hashes; es versiona. |
| `secrets.auto.tfvars.json` | Secrets locals carregats automàticament; no es publica. |
| `terraform.tfstate` | Associació entre adreces Terraform i IDs reals, amb atributs que poden incloure secrets. No es publica. |
| `.terraform/` | Providers i metadades locals d'`init`; no es publica. |

Els noms dels fitxers organitzen el codi: Terraform llegeix conjuntament els `.tf` d'un directori. `environments/` és una carpeta; **no existeix un mòdul intermedi `environment` en la composició actual**.

```hcl
module "minio" {
  source      = "../../modules/minio"
  name        = "xxaa2-prod-minio"
  environment = "prod"
  image       = docker_image.minio.image_id
  networks    = [docker_network.net["data"].name, docker_network.net["monitor"].name]
  volume_name = docker_volume.data["minio"].name
  host_port   = 9101
  root_password = var.secrets["minio"]
}
```

Aquest exemple abreujat mostra el contracte: el root decideix **quins recursos i valors** usar, i el mòdul defineix **com configurar el servei**. Els volums i les xarxes pertanyen al root, no al mòdul del contenidor. Això permet retirar contenidors conservant les dades.

Conceptes que apareixen al codi:

- `resource`: objecte gestionat, com una xarxa o un contenidor. `docker_container.nginx` és una adreça Terraform; `xxaa2-prod-lb` és el nom Docker.
- `locals`: expressions reutilitzades dins el mòdul; no són variables d'entrada.
- `var.*`: dades d'entrada. `sensitive` oculta habitualment la sortida, però no xifra l'estat.
- `count`: crea 2 o 3 instàncies del mòdul web. `count.index` identifica cadascuna.
- `for_each`: crea un recurs per clau, per exemple xarxes o volums.
- `depends_on`: ordena dependències. La salut també depèn dels healthchecks i de `wait` del provider.
- `templatefile`: substitueix variables a una configuració Nginx, Prometheus o Alloy.
- `triggers` / `triggers_replace`: detecten canvis de fonts o IDs que requereixen reconstrucció o nova inicialització.
- `terraform_data.seed` i `local-exec`: executen la càrrega inicial de MinIO amb un contenidor temporal.
- `prevent_destroy`: impedeix que Terraform elimini un volum protegit. No és una còpia de seguretat.

## 4. Els serveis i per què existeixen

Hi ha **14 contenidors a dev i 16 a prod**, 30 en total. Els 14 mòduls no equivalen a 14 contenidors per entorn: `web` s'instancia diverses vegades i `redis` només a prod.

| Mòdul | Responsabilitat |
| --- | --- |
| `web` | Flask atén HTTP; Gunicorn executa un worker amb quatre threads. Un procés simplifica el registre de mètriques. |
| `nginx` | Punt d'entrada, proxy invers i balancejador entre les webs. |
| `postgresql` | Dades duradores: notes en un volum propi de cada entorn. |
| `redis` | Còpia temporal de la llista de notes a prod; no és la font permanent de dades. |
| `minio` | Objectes compartits entre les rèpliques del mateix entorn. |
| `prometheus` | Recull sèries temporals i avalua regles d'alerta. |
| `cadvisor` | Obté mètriques reals de CPU i memòria dels contenidors. |
| `nginx_exporter` | Tradueix `stub_status` de Nginx al format Prometheus. |
| `grafana` | Mostra dashboards i permet consultar mètriques i logs. |
| `loki` | Emmagatzema i consulta logs amb etiquetes. |
| `alloy` | Descobreix contenidors i envia els seus logs a Loki. |
| `socket_proxy` | Dona a Alloy accés limitat de lectura a l'API Docker en una xarxa interna. |
| `alertmanager` | Agrupa alertes i envia notificacions i resolucions. |
| `mailpit` | Servidor SMTP de laboratori i bústia web; no reenvia correus a Internet. |

## 5. Peticions, base de dades i caché

Una petició entra per `8080` a dev o `8081` a prod. Nginx selecciona una rèplica i Flask executa la ruta. Les notes no viuen al contenidor web: totes les rèpliques del mateix entorn consulten PostgreSQL.

En un `POST /api/notes`, Flask valida un text d'entre 1 i 500 caràcters, fa un `INSERT` parametritzat i confirma la transacció. A prod elimina després `notes:list` de Redis. La invalidació posterior al commit evita anunciar un canvi que encara no s'ha desat.

En un `GET /api/notes` a prod, si Redis té `notes:list`, retorna `hit` i evita la consulta SQL. Si no hi és, llegeix les darreres 100 notes de PostgreSQL i desa la llista amb **TTL de 30 segons**: retorna `miss`. Si Redis falla, consulta PostgreSQL i indica `unavailable`. A dev indica `disabled`. Una lectura concurrent amb una escriptura pot conservar temporalment una còpia antiga; no hi ha consistència estricta de la caché.

`db/init.sh` s'executa quan PostgreSQL inicialitza un volum buit. Crea l'usuari amb `SELECT` i `INSERT`, i permisos sobre la seqüència. Recrear el contenidor amb el mateix volum no reinicialitza totes les notes ni aplica automàticament una nova contrasenya SQL.

| Ruta | Finalitat |
| --- | --- |
| `/` | UI i rèplica que ha servit l'HTML. |
| `/api/instance` | Identificador de la rèplica que ha atès aquesta petició. |
| `/api/notes` | GET de lectura i POST d'escriptura. |
| `/health` | El procés web respon. |
| `/ready` | PostgreSQL i la taula són accessibles; healthcheck de la web. |
| `/status` | Comprova PostgreSQL, Redis configurat i MinIO; la UI s'actualitza cada 5 s. |
| `/metrics` | Comptadors, latència i disponibilitat de dependències per a Prometheus. |
| `/assets/banner.svg`, `/assets/guia.txt` | Objectes llegits de MinIO amb capçalera `X-Asset-Store: minio`. |

`/status` pot retornar 503 si Redis falla mentre `/ready` continua correcte: encara podem servir notes des de PostgreSQL. El healthcheck informa; `unhealthy` per si sol no ordena un reinici Docker.

## 6. Nginx i alta disponibilitat web

La configuració és a `infra/modules/nginx/templates/nginx.conf.tftpl`. `upstream` agrupa els backends i `proxy_pass` hi dirigeix el trànsit. Sense indicar un altre mètode, s'utilitza **round-robin**, adequat aquí perquè les rèpliques tenen recursos i peticions semblants i no guarden sessions locals.

`max_fails=1 fail_timeout=5s` fa detecció passiva: una petició detecta la fallada i el backend s'exclou temporalment. Passat el termini, es pot tornar a provar. Nginx no consulta els healthchecks Docker. `proxy_next_upstream error timeout` permet intentar una altra rèplica dins els límits configurats; un POST ja enviat no es reenvia amb l'opció `non_idempotent`.

`zone` comparteix l'estat entre workers. `resolver 127.0.0.11` i `resolve` actualitzen les IP dels noms Docker. La UI i les capçaleres mostren qui ha respost; altres peticions de la UI també consumeixen torns del balancejador.

A prod, `restart = "unless-stopped"` reinicia el mateix contenidor si el procés acaba. Una aturada manual amb `docker stop` es respecta. Terraform recrea un contenidor eliminat al següent `apply`; no és un orquestrador de substitució contínua ni un sistema d'autoescalat.

La tolerància a fallades cobreix rèpliques web. Nginx, PostgreSQL, MinIO i el host continuen essent punts únics de fallada. Tres rèpliques al mateix host no protegeixen de l'aturada de l'ordinador.

## 7. Xarxes, volums i MinIO

| Xarxa per entorn | Connexions principals |
| --- | --- |
| `front` | Nginx i webs; Prometheus hi accedeix per recollir mètriques. |
| `data`, interna | Webs, PostgreSQL, MinIO i Redis a prod; Prometheus consulta MinIO. |
| `monitor` | Serveis d'observabilitat; també Nginx i MinIO segons les necessitats del projecte. |
| `docker_api`, interna | Alloy i proxy Docker. |

Els ports publicats escolten a `127.0.0.1`. La base de dades, Redis i l'API S3 no tenen port publicat al host. La consola MinIO sí que és accessible localment.

Un **volum** guarda dades fora del sistema de fitxers efímer del contenidor. Cada entorn té volums per PostgreSQL, MinIO, Prometheus, Grafana, Loki, Alloy, Alertmanager i Mailpit. Redis és reconstruïble i no té persistència RDB/AOF configurada.

MinIO desa `banner.svg` i `guia.txt` al bucket `statics`. La web només permet demanar aquests noms. La inicialització rep les credencials arrel; la web llegeix els objectes anònimament dins la xarxa. El banner es torna a carregar durant el seed: **per demostrar persistència MinIO s'ha d'usar un objecte nou que no generi el seed**, com fa `make test-persistence`.

## 8. Mètriques, logs i alertes

**Una mètrica** és un valor numèric amb temps i etiquetes. **Un log** descriu un esdeveniment. **Una alerta** és el resultat d'una condició sobre mètriques mantinguda durant un temps.

Prometheus consulta cada 10 segons. `up=1` significa que ha pogut recollir mètriques d'un target, no que totes les funcions del servei siguin correctes. PostgreSQL i Redis es comproven funcionalment amb `web_dependency_up`, publicat per la web.

| Consulta PromQL | Interpretació |
| --- | --- |
| `sum(up{job="web"})` | Webs amb endpoint de mètriques accessible: 2 a dev, 3 a prod. |
| `min by (service) (web_dependency_up)` | Pitjor resultat de connexió de les rèpliques a cada dependència. |
| `100 * rate(container_cpu_usage_seconds_total{name!=""}[2m])` | CPU com a percentatge d'un nucli; pot superar 100%. |
| `container_memory_working_set_bytes{name!=""}` | Memòria usada en bytes; no és un percentatge. |
| `sum by (replica) (rate(web_requests_total[1m]))` | Peticions per segon per rèplica. |
| `nginx_up` | L'exporter pot consultar Nginx. `up{job="nginx"}` comprova l'exporter. |
| `ALERTS{alertstate="firing"}` | Alertes que ja han superat el temps exigit. |

La latència p95 del dashboard és una estimació del temps per sota del qual cau el 95% de peticions de l'interval, calculada a partir d'un histograma. No és ni la mitjana ni el màxim.

Els logs segueixen `stdout/stderr → Docker json-file → Alloy → Loki → Grafana`. Flask genera JSON amb ruta, mètode, estat HTTP, durada, entorn, rèplica i `request_id`; Nginx permet correlacionar la mateixa petició. A Grafana Explore, selecciona **Loki**:

```logql
{environment="prod", service="web"} | json
{environment="prod", service="lb"}
```

Docker rota 3 fitxers de 10 MB. Alloy conserva posicions de lectura; Loki configura 7 dies de retenció. Aquesta retenció s'aplica de manera asíncrona; una interrupció llarga o buffers saturats poden perdre logs.

Les vuit regles són `WebReplicaDown`, `InsufficientWebReplicas`, `DependencyDown`, `TargetDown`, `NginxDown`, `ContainerHighCPU`, `ContainerHighMemory` i `HighHTTPErrorRate`. CPU supera 80% d'un nucli, memòria 85% del límit, i errors 10% de 5xx amb almenys 10 peticions en 2 minuts. Per defecte la condició ha de persistir **1 minut**.

El flux d'avís és `Prometheus → Alertmanager → SMTP`. Mailpit rep la còpia local. A prod està configurat també Gmail amb STARTTLS; la recepció externa de FIRING i RESOLVED fou confirmada el 24 de novembre. `make test-alert` verifica Mailpit, no llegeix la bústia Gmail. Alertmanager mostra alertes actives, no un historial permanent de totes les resoltes. Si Prometheus o Alertmanager cauen, no es garanteixen avisos.

## 9. Operacions i proves

| Ordre | Què fa |
| --- | --- |
| `make setup` | Genera secrets que falten; conserva els existents. |
| `make init` | Inicialitza providers i mòduls. |
| `make plan` | Calcula diferències; no executa el desplegament. |
| `make up` | Inicialitza i aplica dev i prod. Pot crear, modificar o substituir recursos. |
| `make stop` / `make start` | Atura/arrenca els mateixos contenidors. |
| `make down ENV=dev` | `terraform destroy` dirigit als mòduls de servei; conserva volums, xarxes i imatges. |
| `make validate` | Comprova format i validesa Terraform. |
| `make unit` | 20 tests per imatge dev/prod. |
| `make test` | Integració real: HTTP, UI, SQL, caché, objectes, mètriques, logs i aïllament. |
| `make test-ha` | Fallada de rèplica, reinici prod i comportament amb Redis caigut. |
| `make test-persistence` | Recrea PostgreSQL i MinIO de prod i verifica dades originals. |
| `make test-monitoring` | Atura observabilitat i comprova que l'aplicació continua. |
| `make test-nginx` | Canvi d'IP de backend i distinció entre salut Nginx/exporter. |
| `make test-alert` | Caiguda, alerta SMTP nova, restauració i correu RESOLVED. |
| `make package` | Genera el ZIP verificat per entregar. |

Les proves de fallades s'executen d'una en una. `make down` té un ús específic de manteniment: després cal un pla complet. Un `terraform destroy` sense destinacions queda bloquejat pels volums protegits. El flux de defensa conserva les dades deliberadament.

## 10. Relació amb l'enunciat de la pràctica 2

| Exigència | On demostrar-la |
| --- | --- |
| Provider Docker i infraestructura com a codi | `versions.tf`, recursos i `plan/apply`. |
| Dos entorns simultanis | Webs 8080/8081 i `make status`. |
| Dues rèpliques dev i almenys tres prod, visibles a la UI | Botó de petició i `/api/instance`. |
| Política de balanceig argumentada | Plantilla Nginx i justificació round-robin. |
| Caché de producció | Redis `miss → hit` i invalidació després d'un POST. |
| Estat, CPU i memòria | Prometheus, cAdvisor i Grafana. |
| Logs centralitzats consultables | Alloy, Loki i Explore de Grafana. |
| Fitxers compartits consumits per l'app | Banner/guia MinIO i capçalera de resposta. |
| Alertes activables a la demo | Aturar una rèplica, mostrar FIRING i recuperar-la. |
| Alta disponibilitat web | Respostes de les altres rèpliques i reinici automàtic prod. |
| Mòduls, variables, outputs, tfvars i Makefile | Arbre d'`infra/`, contracte d'un mòdul i ordres. |
| README, diagrama, proves i outputs | `README.md`, `docs/resultats.md` i evidències. |
| GitHub públic amb progrés i ZIP al campus | Repositori públic, historial de commits i `dist/XXAA_2.zip`. |

## 11. Preguntes per estudiar sense mirar el codi

1. **Per què no basta Docker?** Docker executa; Terraform declara recursos, dependències i canvis reproduïbles.
2. **Per què dos roots?** Per gestionar entorns i estats separats que coexisteixen.
3. **Què es comparteix entre rèpliques?** Dades PostgreSQL, objectes MinIO i caché Redis a prod. Dev i prod no comparteixen aquests magatzems.
4. **Qui reinicia una web?** Docker si acaba el procés i la política ho permet. Nginx només encamina; Terraform recrea recursos quan apliques.
5. **Si `up=1`, tot funciona?** Només acredita la recollida de mètriques; les dependències tenen comprovacions pròpies.
6. **Com proves persistència?** Dada única abans, ID de contenidor diferent després i mateixa dada llegida del volum conservat.
7. **Si cau Grafana, cau la web?** No; perdem la visualització, però el camí de dades continua independent.
8. **Mailpit envia a Gmail?** No. Alertmanager envia una còpia a cadascun dels dos destins configurats.
9. **On són els secrets?** Fitxers locals exclosos; també poden existir dins l'estat Terraform i la configuració del contenidor.
10. **Què falta per ser alta disponibilitat completa?** Eliminar punts únics de fallada, distribuir entre hosts i gestionar redundància de dades i balancejadors.

Per repassar: explica primer els quatre recorreguts —peticions, dades, mètriques i logs—; després practica el [flux de presentació](defensa.md) amb un cronòmetre.
