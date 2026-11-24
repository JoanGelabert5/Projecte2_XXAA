# Mòduls reutilitzables per servei

Cada directori representa un servei Docker. Es pot copiar amb les seves plantilles i consumir des d’un altre mòdul arrel, sense copiar dev/prod ni un mòdul genèric auxiliar.

| Fitxer | Responsabilitat |
| --- | --- |
| `main.tf` | Contenidor i configuració específica del servei |
| `variables.tf` | Entrades amb tipus, descripcions, defaults i secrets sensibles |
| `outputs.tf` | ID i nom del contenidor |
| `versions.tf` | Compatibilitat amb Terraform i el provider Docker; no configura el daemon |
| `templates/` | Configuracions pròpies, resoltes amb `path.module`, quan són necessàries |
| `moved.tf` | Compatibilitat amb les adreces Terraform anteriors |
| `README.md` | Contracte del mòdul i dependències |

El consumidor configura el provider i gestiona imatges, xarxes i volums. Els mòduls reben aquests recursos per variables. Així es poden retirar els serveis sense destruir els volums, i es poden compartir recursos sense duplicar-los. Els valors per defecte són adequats per al laboratori i s’han de revisar per a un desplegament públic.

## Exemple de composició

```hcl
module "minio" {
  source        = "../../modules/minio"
  name          = "exemple-minio"
  environment   = "demo"
  project       = "exemple"
  image         = docker_image.minio.image_id
  networks      = [docker_network.demo.name]
  volume_name   = docker_volume.objects.name
  host_port     = 9201
  root_user     = "admin"
  root_password = var.minio_password
}
```

Els entorns `dev` i `prod` de la pràctica mostren la composició completa dels serveis.

## Responsabilitats i límits

- `postgresql`: inicialitza la base de dades; el consumidor aporta el script que crea l’usuari de l’aplicació i el seu esquema. Canviar variables no modifica rols ja desats en un volum.
- `redis`: cau en memòria, sense persistència RDB/AOF; adequada per dades reconstruïbles.
- `minio`: magatzem d’objectes; crear buckets o carregar fitxers és responsabilitat del consumidor. La pràctica ho fa amb `terraform_data.seed`.
- `web`: aplicació de notes del projecte; necessita una imatge compatible amb el seu contracte d’entorn i rutes de salut.
- `nginx`: round-robin per a backends HTTP al port 5000, detecció passiva i stub_status intern.
- `prometheus`: mètriques i regles del laboratori; necessita endpoints compatibles i exposa els destins configurables.
- `grafana`: fonts Prometheus/Loki i un dashboard JSON aportat pel consumidor.
- `loki`: logs en filesystem; permet substituir tota la configuració inclosa.
- `alloy`: recull logs Docker amb les etiquetes `xxaa.project`, `xxaa.environment` i `xxaa.service`, i els envia a Loki.
- `alertmanager`: còpia SMTP local i còpia externa opcional amb STARTTLS; les contrasenyes no tenen valors reals per defecte.
- `mailpit`: captura de correus, sense reenviament extern.
- `cadvisor`: necessita un host Linux amb Docker i muntatges del host; funciona en mode privilegiat.
- `socket_proxy`: requereix el socket Docker local, exposa les consultes necessàries i desactiva POST; s’ha d’aïllar en una xarxa interna.
- `nginx_exporter`: transforma stub_status en mètriques; la imatge mínima no du shell i no incorpora healthcheck Docker.

Els mòduls són reutilitzables dins aquest contracte, no una plataforma universal per a qualsevol desplegament. No inclouen orquestració multi-host, autoescalat ni TLS públic per a les interfícies web. Els secrets marcats com a sensibles també poden quedar a l’estat Terraform.
