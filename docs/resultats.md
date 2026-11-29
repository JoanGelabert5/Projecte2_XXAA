# Resultats vigents de la pràctica 2

Revisió del **29 de novembre de 2026**, amb **Pràctica 2 - Infraestructure as Code-1.pdf** com a únic enunciat de referència. La implementació actual usa Nginx i mòduls Terraform específics per servei. Hi ha 30 contenidors: 14 a dev i 16 a prod.

## Estat verificat el 29 de novembre

- `make validate`: format correcte i configuracions dev/prod vàlides.
- Plans complets de dev i prod: codi 0, `No changes`.
- `make unit`: 20 tests correctes a cadascuna de les imatges dev i prod.
- `make test`: integració completa correcta, amb 2 rèpliques dev i 3 prod, SQL, Unicode, Redis MISS/HIT, MinIO, mètriques i logs correlacionats.
- Els 28 contenidors amb healthcheck Docker estaven healthy; els 2 exporters Nginx es comproven a través de Prometheus. Tots els targets de Prometheus responien.
- GitHub confirma visibilitat **public** per a [Projecte2_XXAA](https://github.com/JoanGelabert5/Projecte2_XXAA).

La [primera integració del 29 de novembre](evidencies/20261129T171552Z-smoke.txt) i la [integració posterior a la recreació de dev](evidencies/20261129T173246Z-smoke.txt) han acabat en PASS. Aquesta darrera torna a verificar tots els targets, Grafana i els logs correlacionats després de l’assaig. Els apartats següents distingeixen les proves d’avui de les executades anteriorment.

## Assaig destroy, plan i apply de dev

El 29/11 s’ha executat el cicle del guió amb una nota única: `make down ENV=dev`, `terraform plan` i `terraform apply`. S’han retirat i recreat **15 recursos Terraform: 14 contenidors i el recurs seed**. Els 8 volums s’han conservat; la nota s’ha llegit directament per SQL amb un ID PostgreSQL nou. Prod ha mantingut els seus 16 IDs i ha continuat responent. El pla final dev no tenia canvis.

Durada observada: **32,9 segons** amb les imatges ja construïdes, incloses les verificacions. No és una garantia per a qualsevol ordinador ni per a la primera instal·lació. [Sortida completa de l’assaig](evidencies/20261129-cicle-dev.txt).

## Composició actual

Dev i prod defineixen directament els seus recursos a `infra/environments/dev/` i `infra/environments/prod/`. Comparteixen els mòduls `postgresql`, `redis`, `minio`, `web`, `nginx`, `prometheus`, `grafana`, `loki`, `alloy`, `alertmanager`, `mailpit`, `cadvisor`, `socket_proxy` i `nginx_exporter`. Redis s'instancia només a prod.

Cada mòdul té recursos, variables, outputs, versions i documentació; les plantilles són dins el mòdul corresponent. No hi ha cap mòdul intermedi `environment` ni dependència del mòdul genèric `service`. Els `moved.tf` conserven la migració de les adreces antigues.

El Makefile executa Terraform i Docker directament. Les ordres Docker indiquen `--host unix:///var/run/docker.sock`; ja no s'exporta `DOCKER_CONTEXT=default`. Si el terminal té aquesta variable definida, cal executar `unset DOCKER_CONTEXT` abans de Terraform.

## Proves funcionals guardades

| Prova | Què acredita | Evidència |
| --- | --- | --- |
| Integració, 29/11 | Dos entorns simultanis; repartiment 6 peticions per rèplica; SQL, Redis, MinIO, mètriques i logs | [smoke](evidencies/20261129T171552Z-smoke.txt) |
| Fallada web, 23/11 | 24/24 respostes HTTP 200 amb una rèplica aturada; POST desat una vegada; reincorporació i reinici de procés prod | [HA](evidencies/20261123T110114Z-ha.txt) |
| DNS i exporter, 23/11 | IP de web canviada sense reiniciar Nginx; distinció entre exporter disponible i Nginx caigut | [Nginx](evidencies/20261123T110132Z-nginx.txt) |
| Persistència, 23/11 | Nota conservada amb ID PostgreSQL nou; objecte únic conservat amb ID MinIO nou | [persistència](evidencies/20261123T110200Z-persistence.txt) |
| Monitorització independent, 23/11 | Observabilitat aturada als dos entorns mentre web, dades i objectes continuen funcionant | [monitorització](evidencies/20261123T110221Z-monitoring.txt) |
| SMTP local, 25/11 | Nou correu FIRING de WebReplicaDown i nou RESOLVED després de recuperar la rèplica | [alerta](evidencies/20261125T165200Z-alert.txt) |
| SMTP Gmail, 24/11 | Configuració SMTP segura, prova local correcta i confirmació humana de recepció externa | [Gmail](evidencies/20261124-smtp-gmail.txt) |
| Unitàries, 23/11 | Sortida guardada de les 20 proves de l'aplicació; repetides amb èxit el 29/11 | [unitàries](evidencies/unitaries.txt) |
| Configuracions, 23/11 | Terraform, Nginx, regles Prometheus, Alertmanager i Alloy | [validació](evidencies/validacio-final.txt) |
| UI, 23/11 | Rèpliques visibles, assets MinIO, panells i logs renderitzats | [navegador](evidencies/navegador.txt) |

Les proves de fallades es passen seqüencialment i restauren els components aturats. Les dates de la taula indiquen l'execució acreditada per cada fitxer; una configuració conservada no equival a una nova execució de la prova.

## Alertes i recepció real

A prod, Alertmanager envia una còpia a Mailpit i una altra a `smtp.gmail.com:587` amb STARTTLS. Dev continua amb la captura local. La configuració Gmail està activada al fitxer local de prod i es conserva fora del repositori i del ZIP.

El 24 de novembre es va executar la prova i l'usuari va confirmar explícitament la recepció dels dos correus, FIRING i RESOLVED, a la seva bústia Gmail. Aquesta confirmació consta a l'[evidència SMTP](evidencies/20261124-smtp-gmail.txt). `make test-alert` comprova Mailpit; no consulta Gmail. Una nova execució s'ha de distingir dels correus antics amb la data i l'estat.

## Captures

![Aplicació prod](evidencies/web-prod.png)

![Mètriques Grafana prod](evidencies/grafana-prod.png)

![Logs de Flask i Nginx a Grafana](evidencies/grafana-logs-prod.png)

![Panells Nginx](evidencies/grafana-nginx-prod.png)

![Correu SMTP local](evidencies/mailpit-prod.png)

Les captures corresponen a les verificacions anteriors de Nginx. També es conserven les captures dev i mòbil, i els [IDs i digests d'imatges provades](evidencies/imatges-provades.json).

## Historial de canvis

- El 23/11 es va substituir HAProxy per Nginx amb round-robin, detecció passiva, DNS dinàmic i exporter. La configuració actual és a `infra/modules/nginx/templates/nginx.conf.tftpl`.
- El 24/11 es va eliminar el mòdul intermedi d'entorn i, després, es van introduir els 14 mòduls per servei. Les migracions varen conservar els recursos Docker, sense altes, canvis ni baixes: [migració d'entorns](evidencies/20261124-migracio-entorns.txt) i [mòduls per servei](evidencies/20261124-moduls-per-servei.txt).
- Les afirmacions sobre `DOCKER_CONTEXT=default`, `infra/templates/` o el mòdul `service` dins aquestes evidències són històriques. El README i la composició descrita en aquest document indiquen l'estat vigent.
- Els [resultats HAProxy](resultats-haproxy.md), i els intents inicials fallits de les subcarpetes de desenvolupament, es conserven com a historial; no s'utilitzen com a proves noves de Nginx.

## Límits i lliurament

La capa web tolera la fallada d'una rèplica en un sol host. El balancejador, PostgreSQL, Redis, MinIO i l'ordinador no tenen redundància completa. La monitorització pot fallar sense aturar la web, però sense Prometheus/Alertmanager no es garanteixen avisos. La retenció de logs està configurada; no s'ha esperat set dies per observar-ne l'esborrat.

El repositori GitHub és públic i conserva l'historial de desenvolupament. El paquet `dist/XXAA_2.zip` conté fonts, documentació, captures, proves, manifest i historial; exclou secrets, estats, plans, volums i PDFs d'enunciats. La pujada al campus queda a càrrec de l'alumne.

Per preparar l'exposició: [guia d'estudi](estudi.md) i [guió cronometrat](defensa.md).
