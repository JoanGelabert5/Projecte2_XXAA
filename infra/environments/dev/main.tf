locals {
  root      = abspath("${path.module}/../../..")
  prefix    = "xxaa2-dev"
  web_names = [for i in range(2) : "${local.prefix}-web-${i + 1}"]
  images = {
    postgres       = "postgres:17-alpine"
    redis          = "redis:7.4-alpine"
    nginx          = "nginx:1.30.7-alpine"
    nginx_exporter = "nginx/nginx-prometheus-exporter:1.5.1"
    prometheus     = "prom/prometheus:v3.5.0"
    grafana        = "grafana/grafana:12.2.0"
    loki           = "grafana/loki:3.5.7"
    alloy          = "grafana/alloy:v1.11.3"
    alertmanager   = "prom/alertmanager:v0.28.1"
    cadvisor       = "ghcr.io/google/cadvisor:0.61.1"
    mailpit        = "axllent/mailpit:v1.27.8"
    socket_proxy   = "tecnativa/docker-socket-proxy:0.3.0"
  }
}
resource "docker_image" "services" {
  for_each     = local.images
  name         = each.value
  keep_locally = true
}
resource "docker_image" "web" {
  name = "xxaa2-web:dev"
  build {
    context = local.root
    tag     = ["xxaa2-web:dev"]
  }
  triggers     = { source = sha256(join("", [for f in concat(tolist(fileset(local.root, "app/**")), tolist(fileset(local.root, "assets/**")), tolist(fileset(local.root, "tests/**")), ["Dockerfile", "requirements.txt", "scripts/seed_storage.py"]) : filesha256("${local.root}/${f}") if !strcontains(f, "__pycache__") && !endswith(f, ".pyc")])) }
  keep_locally = true
}
resource "docker_image" "minio" {
  name = "xxaa2-minio:dev"
  build {
    context    = "${local.root}/config"
    dockerfile = "minio.Dockerfile"
    tag        = ["xxaa2-minio:dev"]
  }
  triggers     = { source = filesha256("${local.root}/config/minio.Dockerfile") }
  keep_locally = true
}
resource "docker_network" "net" {
  for_each = toset(["front", "data", "monitor", "docker_api"])
  name     = "${local.prefix}-${each.key}"
  internal = contains(["data", "docker_api"], each.key)
  labels {
    label = "xxaa.project"
    value = "practica2"
  }
  labels {
    label = "xxaa.environment"
    value = "dev"
  }
}
resource "docker_volume" "data" {
  for_each = toset(["postgres", "minio", "prometheus", "grafana", "loki", "alloy", "alertmanager", "mailpit"])
  name     = "${local.prefix}-${each.key}"
  labels {
    label = "xxaa.project"
    value = "practica2"
  }
  labels {
    label = "xxaa.environment"
    value = "dev"
  }
  # Un destroy exigeix retirar expressament aquesta protecció.
  lifecycle { prevent_destroy = true }
}
module "db" {
  source      = "../../modules/service"
  name        = "${local.prefix}-db"
  environment = "dev"
  service     = "db"
  image       = docker_image.services["postgres"].image_id
  networks    = [docker_network.net["data"].name]

  aliases     = ["db"]
  env         = ["POSTGRES_DB=notes", "POSTGRES_USER=postgres", "POSTGRES_PASSWORD=${var.secrets["db_admin"]}", "DB_USER=notes_app", "DB_PASSWORD=${var.secrets["db_app"]}"]
  mounts      = [{ target = "/var/lib/postgresql/data", source = docker_volume.data["postgres"].name }]
  uploads     = { "/docker-entrypoint-initdb.d/01-init.sh" = file("${local.root}/db/init.sh") }
  healthcheck = ["CMD-SHELL", "PGPASSWORD=\"$DB_PASSWORD\" psql -h 127.0.0.1 -U \"$DB_USER\" -d \"$POSTGRES_DB\" -v ON_ERROR_STOP=1 -c 'SELECT 1 FROM notes LIMIT 1' >/dev/null"]
  wait        = true
  restart     = "no"
  memory      = 384
}
module "minio" {
  source      = "../../modules/service"
  name        = "${local.prefix}-minio"
  environment = "dev"
  service     = "minio"
  image       = docker_image.minio.image_id
  networks    = [docker_network.net["data"].name, docker_network.net["monitor"].name]

  aliases     = ["minio"]
  env         = ["MINIO_ROOT_USER=xxaa_admin", "MINIO_ROOT_PASSWORD=${var.secrets["minio"]}", "MINIO_PROMETHEUS_AUTH_TYPE=public"]
  mounts      = [{ target = "/data", source = docker_volume.data["minio"].name }]
  ports       = { "9001" = 9001 }
  healthcheck = ["CMD", "curl", "-fsS", "http://127.0.0.1:9000/minio/health/live"]
  wait        = true
  restart     = "no"
  memory      = 512
}
module "web" {
  count       = 2
  source      = "../../modules/service"
  name        = local.web_names[count.index]
  environment = "dev"
  service     = "web"
  image       = docker_image.web.image_id
  networks    = [docker_network.net["front"].name, docker_network.net["data"].name]

  aliases     = ["web-${count.index + 1}"]
  env         = ["APP_ENV=dev", "INSTANCE_ID=${local.web_names[count.index]}", "DB_HOST=db", "DB_NAME=notes", "DB_USER=notes_app", "DB_PASSWORD=${var.secrets["db_app"]}", "CACHE_ENABLED=false", "REDIS_HOST=cache", "REDIS_PASSWORD=${var.secrets["redis"]}", "MINIO_URL=http://minio:9000"]
  healthcheck = ["CMD", "python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:5000/ready', timeout=5)"]
  wait        = true
  read_only   = true
  tmpfs       = { "/tmp" = "rw,noexec,nosuid,size=64m" }
  restart     = "no"
  memory      = 192
  depends_on  = [module.db, module.minio, terraform_data.seed]
}
module "lb" {
  source      = "../../modules/service"
  name        = "${local.prefix}-lb"
  environment = "dev"
  service     = "lb"
  image       = docker_image.services["nginx"].image_id
  networks    = [docker_network.net["front"].name, docker_network.net["monitor"].name]

  aliases     = ["lb"]
  ports       = { "8080" = 8080 }
  uploads     = { "/etc/nginx/nginx.conf" = templatefile("${path.module}/../../templates/nginx.conf.tftpl", { web_names = local.web_names, environment = "dev" }) }
  healthcheck = ["CMD-SHELL", "wget -q -O /dev/null http://127.0.0.1:8082/health"]
  wait        = true
  restart     = "no"
  memory      = 128
  depends_on  = [module.web]
}

resource "terraform_data" "seed" {
  triggers_replace = [module.minio.id, docker_image.web.image_id]
  provisioner "local-exec" {
    working_dir = local.root
    command     = "python3 scripts/lab.py seed dev"
  }
}
