# Execucions de desenvolupament

Aquestes sortides són anteriors a les proves finals referenciades a `../../../resultats-haproxy.md`. Es conserven per traçabilitat.

- `100640Z-ha`: un error de connexió inicial podia retornar HTTP 503 abans que el healthcheck retiràs la rèplica. Corregit amb redistribució d’HAProxy per fallada de connexió.
- `101545Z-ha`: el test emprava `docker kill`, que es considera una aturada administrativa. Corregit per finalitzar el procés Gunicorn dins el contenidor i verificar el comptador de reinicis.
- `101753Z-alert`: una alerta anterior encara activa podia impedir un correu nou per la deduplicació d’Alertmanager. Ara el test espera una situació inicial sense l’alerta i compara IDs nous per a firing i resolució.
- `100729Z-alert`: notificació local provada, però el text final encara esmentava una configuració de Gmail pendent. Aquesta opció es va descartar a petició de l’usuari; la versió final només captura SMTP a Mailpit.
- Els smoke i persistència anteriors també passen, però la persistència final amplia la prova a un objecte únic de MinIO.

La correcció de la idempotència també va requerir explicitar `memory_swap`, ajustar l’opció de seguretat del contenidor privilegiat, donar una xarxa amb sortida a la consola MinIO i excloure `__pycache__` del hash de construcció. Els dos plans finals no proposen canvis.
