# Resultats vigents amb Nginx · actualitzat el 24 de novembre de 2026

La versió actual usa **Nginx Open Source 1.30.7**, amb round-robin, descoberta DNS de les rèpliques i detecció passiva de fallades. Els exporters oficials `nginx/nginx-prometheus-exporter:1.5.1` mantenen les mètriques del balancejador a Prometheus. Hi ha **30 contenidors: 14 dev i 16 prod**; els 28 serveis amb healthcheck Docker estan healthy i els dos exporters mínims es comproven amb Prometheus.

Les evidències de la versió anterior es conserven al [resultat històric amb HAProxy](resultats-haproxy.md). No s'han reescrit ni presentat com si fossin proves de Nginx.

## Mòduls per servei · 24 de novembre de 2026

S’ha substituït el mòdul genèric de contenidor per 14 mòduls específics amb interfícies documentades i plantilles pròpies. La composició dev/prod continua als roots. La plantilla Nginx ara és `infra/modules/nginx/templates/nginx.conf.tftpl`; les referències anteriors d’aquest document corresponen a les verificacions històriques.

La migració amb `moved` conserva els 30 contenidors originals: **0 altes, 0 modificacions i 0 baixes** als dos entorns. Els plans finals no tenen canvis. Durant la migració es va validar un exemple MinIO copiat fora del projecte; posteriorment s’ha retirat la carpeta d’exemple del lliurament. També s’han comprovat els plans de retirada sense eliminar dades.

- [Evidència de la migració i verificacions](evidencies/20261124-moduls-per-servei.txt).
- [Integració després de la migració: PASS](evidencies/20261124T171603Z-smoke.txt).
- [Intent inicial amb context Docker incorrecte](evidencies/20261124T171458Z-smoke.txt): conservat per transparència. El Makefile usa ara el daemon `default` per defecte, igual que Terraform.
- [SMTP Gmail verificat anteriorment](evidencies/20261124-smtp-gmail.txt): la configuració i les credencials es conserven.


## Què ha canviat

- El balancejador de cada entorn ara és Nginx; les URLs web continuen als ports 8080 i 8081.
- La plantilla és `infra/templates/nginx.conf.tftpl`. `upstream` agrupa les webs, amb pesos iguals i round-robin per defecte.
- `max_fails=1 fail_timeout=5s` detecta fallades amb trànsit real. Nginx OSS no fa les sondes actives d'HAProxy a `/ready`. Docker continua comprovant `/ready` de les webs.
- `zone`, `resolver` i `resolve` comparteixen estat entre workers i actualitzen IPs amb el DNS de Docker.
- `proxy_next_upstream error timeout` permet reintents, però `non_idempotent` no s'activa: un POST ja enviat no es reenvia a un altre backend. No hi ha garantia de zero errors per a peticions en curs.
- Els logs JSON de Nginx inclouen upstream, codi, temps i el request_id retornat per l'aplicació; la prova els correlaciona amb els de Flask a Loki/Grafana.
- Prometheus consulta l'exporter al port intern 9113; aquest consulta `/stub_status` al port intern 8082. No es publiquen aquests ports al host.
- La regla nova `NginxDown` vigila `nginx_up == 0` durant un minut. `TargetDown` continua vigilant si l'exporter mateix deixa de respondre. Hi ha vuit regles en total.
- Grafana inclou dos panells addicionals de disponibilitat i peticions Nginx. El comptador global Nginx també inclou consultes internes de salut i de l'exporter.

## Proves executades després de la migració

| Prova | Resultat | Sortida real |
| --- | --- | --- |
| Integració dev/prod | Round-robin 6 peticions per rèplica; notes Unicode, Redis MISS/HIT, MinIO, aïllament, mètriques Nginx i logs correlacionats | [smoke](evidencies/20261123T110107Z-smoke.txt) |
| Fallada de web | 24/24 HTTP 200 des del primer trànsit després d'aturar una rèplica; POST conservat una sola vegada; reincorporació correcta | [HA](evidencies/20261123T110114Z-ha.txt) |
| Polítiques de reinici i Redis | Procés web prod reiniciat, dev aturat sense reinici, lectura SQL quan Redis falla | [HA](evidencies/20261123T110114Z-ha.txt) |
| DNS amb canvi real d'IP | Web prod recreada de 172.26.0.4 a 172.26.0.7; Nginx la reincorpora mantenint el mateix contenidor de balanceig | [Nginx](evidencies/20261123T110132Z-nginx.txt) |
| Distinció proxy/exporter | Nginx aturat: nginx_up=0 i exporter UP; Nginx restaurat: nginx_up=1 | [Nginx](evidencies/20261123T110132Z-nginx.txt) |
| Persistència | PostgreSQL recreat amb nota conservada per SQL; MinIO recreat amb objecte únic conservat via S3 | [persistència](evidencies/20261123T110200Z-persistence.txt) |
| Monitorització independent | Els nou serveis d’observabilitat de cada entorn aturats, inclòs l’exporter; web i dades operatius; serveis restaurats | [monitorització](evidencies/20261123T110221Z-monitoring.txt) |
| Alertes SMTP | Nova alerta WebReplicaDown rebuda a Mailpit i nou correu RESOLVED després de recuperar la rèplica | [alerta](evidencies/20261123T110245Z-alert.txt) |
| Unitàries | 20 tests OK dins la imatge web | [unitaries.txt](evidencies/unitaries.txt) |
| Configuració i salut | Terraform, nginx -t, 8 regles Prometheus, Alertmanager, Alloy i comprovacions dels 30 contenidors | [validació](evidencies/validacio-final.txt) |
| Idempotència | Plans dev/prod amb codi 0 i sense canvis | [dev](evidencies/plan-dev.txt), [prod](evidencies/plan-prod.txt) |
| Navegador | UI, rèpliques, banner MinIO, mètriques i logs JSON renderitzats a Grafana | [navegador](evidencies/navegador.txt) |

Les proves de fallades s'executen seqüencialment i restauren els serveis aturats. `make test-nginx` usa un contenidor temporal per reservar l'antiga IP de la rèplica i forçar-ne una de nova; l'elimina en acabar. No és un servei persistent de la pràctica.

La primera execució de smoke després de desplegar va arribar abans de la primera actualització de `nginx_up`. La prova ara espera aquesta mètrica, igual que ja esperava els altres targets. La sortida inicial es conserva a [desenvolupament](evidencies/desenvolupament-nginx/20261123T105944Z-smoke.txt); la fila d'integració anterior correspon a la repetició completa que passa.

## Captures de la versió Nginx

![Aplicació prod](evidencies/web-prod.png)

![Mètriques Grafana prod](evidencies/grafana-prod.png)

![Logs de Flask i Nginx a Grafana](evidencies/grafana-logs-prod.png)

![Panells Nginx](evidencies/grafana-nginx-prod.png)

![Correu SMTP de demostració](evidencies/mailpit-prod.png)

També es guarden les captures de dev i de la web mòbil. Els IDs i digests de les imatges desplegades són a [imatges-provades.json](evidencies/imatges-provades.json).

## Abast i lliurament

La capa web tolera fallades de rèpliques en un sol host. Nginx, PostgreSQL i MinIO continuen essent instàncies úniques per entorn; no s'ha implementat alta disponibilitat de tota la infraestructura. La monitorització pot fallar sense aturar la web, però durant aquella aturada no es garanteixen avisos.

La retenció dels logs està configurada, però no s'ha esperat set dies per observar-ne l'esborrat. Mailpit captura SMTP local: no s'ha entregat cap missatge a Gmail. La prova de NginxDown comprova la mètrica de fallada; la prova completa de notificació SMTP provoca WebReplicaDown.

El ZIP es regenera amb les fonts, documentació, captures, evidències i historial Git. Queden pendents la publicació pública a GitHub i l'entrega al campus. Les instruccions d'ús i la justificació detallada són al [README](../README.md) i al [guió de defensa](defensa.md).

## Simplificació dels entorns · 24 de novembre de 2026

S’ha eliminat el mòdul intermedi `environment`. Dev i prod defineixen directament recursos i serveis, amb rèpliques, ports i reinicis explícits. Comparteixen el mòdul `service` i les plantilles d’`infra/templates`. Els llindars d’alertes i els secrets continuen configurables.

Els blocs `moved` han migrat 41 adreces de dev i 43 de prod. Els dos plans guardats s’han inspeccionat abans d’aplicar-los: totes les accions eren `no-op`. Les dues aplicacions han acabat amb **0 added, 0 changed, 0 destroyed**. S’han comparat tots els IDs amb els estats anteriors: cap contenidor, xarxa, volum, imatge ni recurs seed ha canviat d’ID. Els 30 contenidors existents s’han deixat en marxa. Les ordres de destrucció dirigida i les proves de reemplaçament ara usen adreces `module.<servei>`.

Validació posterior: `make validate`, plans dev/prod sense canvis i [integració completa](evidencies/20261124T062939Z-smoke.txt) correcta. També s’han revisat, sense executar, els plans de `make down`: seleccionen els contenidors i preserven volums, xarxes i imatges. [Resum de la migració](evidencies/20261124-migracio-entorns.txt).
