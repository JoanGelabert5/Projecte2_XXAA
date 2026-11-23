> Històric de la versió amb HAProxy, anterior a la migració a Nginx. Consulta `resultats.md` per a la validació vigent.

# Resultats i evidències · 23 de novembre de 2026

Les proves següents s'han executat sobre Docker real al mateix ordinador, amb dev i prod simultanis. Les sortides inclouen l'hora UTC; les captures del navegador mostren l'hora local Europe/Madrid (UTC+1). No són resultats simulats.

**Estat final:** 28 contenidors en marxa i `healthy` (13 dev, 15 prod), 2 rèpliques web dev i 3 prod. Els dos plans Terraform acaben amb `No changes`. Les proves unitàries i totes les suites d'integració finals passen.

## Entorn de prova

- Ubuntu 26.04.1 LTS, Linux amd64.
- Docker Engine 29.8.2; Terraform 1.17.1; provider Docker 4.6.0.
- GNU Make 4.4.1 instal·lat localment a `~/.local/bin/make`, a partir del paquet oficial d'Ubuntu. No s'ha necessitat instal·lació amb sudo.
- [IDs i digests de les imatges executades](evidencies/haproxy/imatges-provades.json). Les imatges web i MinIO es construeixen localment i no tenen digest de registre.
- [Validació de configuracions i salut dels contenidors](evidencies/haproxy/validacio-final.txt).

## Resultats reproduïbles

| Prova | Resultat observat | Evidència |
| --- | --- | --- |
| Format i sintaxi | `terraform fmt -check`, validate dev/prod, HAProxy, Prometheus amb 7 regles, Alertmanager i Alloy correctes | [validacio-final.txt](evidencies/haproxy/validacio-final.txt) |
| Idempotència | `terraform plan -detailed-exitcode` retorna 0 als dos roots | [dev](evidencies/haproxy/plan-dev.txt), [prod](evidencies/haproxy/plan-prod.txt) |
| Unitàries | 20 tests OK: errors de dependències, caché, invalidació, SQL parametritzat, Unicode, assets, logs i identificació | [unitaries.txt](evidencies/haproxy/unitaries.txt) |
| Integració dev/prod | HTTP, UI, notes Unicode, aïllament de dades, MinIO, Redis MISS → HIT, tots els targets UP, mètriques reals i cerca d'un log únic a través de Grafana | [smoke final](evidencies/haproxy/20261123T102821Z-smoke.txt) |
| Balanceig | 12 peticions dev: 6 per rèplica. 18 peticions prod: 6 per rèplica | [smoke final](evidencies/haproxy/20261123T102821Z-smoke.txt) |
| Fallada d'una web prod | 24/24 respostes HTTP 200; 12 de cada rèplica supervivent | [HA](evidencies/haproxy/20261123T102040Z-ha.txt) |
| Reinici de processos | Gunicorn finalitza dins el contenidor de prod i Docker el reinicia; una rèplica dev aturada queda aturada | [HA](evidencies/haproxy/20261123T102040Z-ha.txt) |
| Redis caigut | L'estat informa de l'avaria, però les notes es llegeixen de PostgreSQL i la web continua disponible | [HA](evidencies/haproxy/20261123T102040Z-ha.txt) |
| Persistència PostgreSQL | Contenidor `10334c37219f` substituït per `d18a9597eb8b`; nota #34 comprovada per SQL directe | [persistència](evidencies/haproxy/20261123T102800Z-persistence.txt) |
| Persistència MinIO | Contenidor `1ca8dc7c52c3` substituït per `8b34b9103b22`; un objecte únic, absent de la inicialització, continua disponible via S3 | [persistència](evidencies/haproxy/20261123T102800Z-persistence.txt) |
| Monitorització independent | Aturats Prometheus, Grafana, Loki, Alloy, cAdvisor, proxy Docker, Alertmanager i Mailpit de cada entorn; web, SQL i MinIO continuen; serveis restaurats | [monitorització](evidencies/haproxy/20261123T100706Z-monitoring.txt) |
| Alerta real | Rèplica prod aturada; `WebReplicaDown` passa a firing després del llindar; nou correu rebut per SMTP a Mailpit | [alerta](evidencies/haproxy/20261123T102107Z-alert.txt) |
| Recuperació | Rèplica restaurada, alerta resolta i nou correu RESOLVED capturat | [alerta](evidencies/haproxy/20261123T102107Z-alert.txt) |
| Retirada i arrencada dev | `down` retira 13 contenidors i el recurs d'inicialització; `up` recrea els 14 recursos, conservant volums i xarxes | [down](evidencies/haproxy/down-dev.txt), [up](evidencies/haproxy/up-dev.txt) |
| Navegador Chromium | Banner de MinIO carregat, botó mostra totes les rèpliques, Grafana renderitza mètriques i logs JSON, cap excepció JavaScript; web mòbil sense desbordament horitzontal | [navegador](evidencies/haproxy/navegador.txt) i captures següents |

Per repetir: segueix l'arrencada del [README](../README.md), `make validate`, `make unit ENV=prod`, `make test` i les ordres `make test-ha`, `make test-persistence`, `make test-monitoring` i `make test-alert`. Executa les proves de fallades una darrere l'altra. Deixen notes i objectes de prova identificables, i restableixen els serveis que aturen.

La captura de la web conté notes de prova. Les captures de Grafana mostren les caigudes i recreacions fetes durant la validació: els canvis en les sèries corresponen a aquestes operacions. Hi pot haver sèries històriques amb el mateix nom de contenidor i IDs diferents.

## Cobertura dels requisits

| Requisit | Implementació i comprovació |
| --- | --- |
| Terraform amb Docker, estructura modular, variables, outputs i tfvars | Dos roots, mòduls `environment` i `service`, bloqueig del provider, plans sense canvis |
| Partir de la pràctica 1 | Flask/Gunicorn, notes PostgreSQL i Redis a prod; correcció d'Unicode i degradació controlada |
| Dev i prod simultanis | Ports, quatre xarxes per entorn, volums, secrets i estats independents; prova d'aïllament |
| 2 webs dev i almenys 3 prod, identificades a la UI | Etiqueta de la rèplica de l'HTML, botó de petició i capçaleres; proves HTTP i navegador |
| Balancejador i justificació de la política | HAProxy amb round-robin, comprovacions actives i DNS Docker; justificació al README i guió |
| HA de la capa web prod; dev pot quedar aturat | Redistribució entre supervivents i `unless-stopped` a prod; prova de fallades |
| CPU, memòria i estat dels contenidors | cAdvisor i Prometheus; Grafana provisionat; mètriques i targets comprovats |
| Logs generats, centralitzats i consultables | JSON de l'aplicació i logs de serveis → Alloy → Loki → Grafana; correlació d'un request_id real |
| Autogestió de logs | Rotació Docker, posicions persistents d'Alloy i retenció Loki; configuració validada |
| MinIO per entorn i fitxers consumits per la web | Dos MinIO amb volums i bucket statics; banner i guia servits a través de la web; persistència S3 provada |
| Alertes per llindars i demo | Set regles Prometheus; avís i resolució enviats per SMTP a Mailpit, amb destinatari joangelabert5@gmail.com |
| Monitorització pot morir | Sense reinici forçat ni dependència d'arrencada de la web; prova d'aturada dels vuit serveis |
| Makefile, inicialització, README, diagrama, tests i outputs | Inclòs al projecte; es documenten les ordres i les evidències reals |
| Historial Git i ZIP | Commits locals reals; `make package` genera ZIP amb fonts, captures, historial i manifest, sense secrets ni estats |
| Repositori públic i entrega al campus | **Pendent de publicació i de lliurament**; no s'ha pujat contingut a cap servei extern |

La caché es desplega només a prod, seguint l'abast de la pràctica 1. La modalitat final de correu acordada és captura SMTP local; el text del destinatari no implica que s'hagi entregat a la bústia real de Gmail.

## Captures

### Aplicació

![Dev amb dues rèpliques i banner de MinIO](evidencies/haproxy/web-dev.png)

![Prod amb tres rèpliques, Redis i banner de MinIO](evidencies/haproxy/web-prod.png)

[Captura de la web en format mòbil](evidencies/haproxy/web-prod-mobile.png).

### Mètriques a Grafana

![Grafana dev: mètriques reals](evidencies/haproxy/grafana-dev.png)

![Grafana prod: mètriques reals](evidencies/haproxy/grafana-prod.png)

### Logs a Grafana

![Grafana prod: logs centralitzats i peticions web JSON](evidencies/haproxy/grafana-logs-prod.png)

[Logs de dev](evidencies/haproxy/grafana-logs-dev.png).

### SMTP de demostració

![Mailpit prod: alertes i recuperacions capturades localment](evidencies/haproxy/mailpit-prod.png)

## Què demostren i què no demostren les proves

La disponibilitat provada cobreix la caiguda d'una rèplica web en un únic host. No cobreix una fallada de la màquina, del balancejador únic ni de PostgreSQL. Les peticions ja iniciades poden fallar durant una avaria. No s'ha fet una prova de càrrega prolongada, ni s'han esperat set dies per observar l'esborrat de Loki: la retenció està configurada i validada. La captura SMTP demostra el recorregut fins a Mailpit; no l'entrega externa.

Alguns logs de cAdvisor adverteixen que no poden llegir `smaps` de determinats processos. Les mètriques de CPU i memòria de cgroups emprades pel dashboard i les alertes sí que han estat comprovades. El monitor pot aturar-se sense afectar l'aplicació, però durant aquesta aturada no s'ofereixen nous avisos.

Les execucions anteriors a les correccions es conserven a [desenvolupament](evidencies/haproxy/desenvolupament/README.md). No s'usen com a prova del resultat final: documenten els errors detectats i corregits, inclòs un test de reinici que inicialment feia servir una aturada administrativa.
