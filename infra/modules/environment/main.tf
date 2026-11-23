locals {
  root           = abspath("${path.module}/../../..")
  prefix         = "xxaa2-${var.environment}"
  production     = var.environment == "prod"
  web_names      = [for i in range(var.replicas) : "${local.prefix}-web-${i + 1}"]
  common_restart = local.production ? "unless-stopped" : "no"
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
  name = "xxaa2-web:${var.environment}"
  build {
    context = local.root
    tag     = ["xxaa2-web:${var.environment}"]
  }
  triggers     = { source = sha256(join("", [for f in concat(tolist(fileset(local.root, "app/**")), tolist(fileset(local.root, "assets/**")), tolist(fileset(local.root, "tests/**")), ["Dockerfile", "requirements.txt", "scripts/seed_storage.py"]) : filesha256("${local.root}/${f}") if !strcontains(f, "__pycache__") && !endswith(f, ".pyc")])) }
  keep_locally = true
}
resource "docker_image" "minio" {
  name = "xxaa2-minio:${var.environment}"
  build {
    context    = "${local.root}/config"
    dockerfile = "minio.Dockerfile"
    tag        = ["xxaa2-minio:${var.environment}"]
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
    value = var.environment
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
    value = var.environment
  }
  # Un destroy exigeix retirar expressament aquesta protecció.
  lifecycle { prevent_destroy = true }
}
module "db" {
  source      = "../service"
  name        = "${local.prefix}-db"
  environment = var.environment
  service     = "db"
  image       = docker_image.services["postgres"].image_id
  networks    = [docker_network.net["data"].name]

  aliases     = ["db"]
  env         = ["POSTGRES_DB=notes", "POSTGRES_USER=postgres", "POSTGRES_PASSWORD=${var.secrets["db_admin"]}", "DB_USER=notes_app", "DB_PASSWORD=${var.secrets["db_app"]}"]
  mounts      = [{ target = "/var/lib/postgresql/data", source = docker_volume.data["postgres"].name }]
  uploads     = { "/docker-entrypoint-initdb.d/01-init.sh" = file("${local.root}/db/init.sh") }
  healthcheck = ["CMD-SHELL", "PGPASSWORD=\"$DB_PASSWORD\" psql -h 127.0.0.1 -U \"$DB_USER\" -d \"$POSTGRES_DB\" -v ON_ERROR_STOP=1 -c 'SELECT 1 FROM notes LIMIT 1' >/dev/null"]
  wait        = true
  restart     = local.common_restart
  memory      = 384
}
module "redis" {
  count       = local.production ? 1 : 0
  source      = "../service"
  name        = "${local.prefix}-redis"
  environment = var.environment
  service     = "redis"
  image       = docker_image.services["redis"].image_id
  networks    = [docker_network.net["data"].name]

  aliases     = ["cache"]
  env         = ["REDIS_PASSWORD=${var.secrets["redis"]}", "REDISCLI_AUTH=${var.secrets["redis"]}"]
  command     = ["sh", "-c", "exec redis-server --save '' --appendonly no --maxmemory 96mb --maxmemory-policy allkeys-lru --requirepass \"$REDIS_PASSWORD\""]
  healthcheck = ["CMD-SHELL", "redis-cli ping | grep -qx PONG"]
  wait        = true
  restart     = local.common_restart
  memory      = 128
}
module "minio" {
  source      = "../service"
  name        = "${local.prefix}-minio"
  environment = var.environment
  service     = "minio"
  image       = docker_image.minio.image_id
  networks    = [docker_network.net["data"].name, docker_network.net["monitor"].name]

  aliases     = ["minio"]
  env         = ["MINIO_ROOT_USER=xxaa_admin", "MINIO_ROOT_PASSWORD=${var.secrets["minio"]}", "MINIO_PROMETHEUS_AUTH_TYPE=public"]
  mounts      = [{ target = "/data", source = docker_volume.data["minio"].name }]
  ports       = { "9001" = var.ports["minio"] }
  healthcheck = ["CMD", "curl", "-fsS", "http://127.0.0.1:9000/minio/health/live"]
  wait        = true
  restart     = local.common_restart
  memory      = 512
}
module "web" {
  count       = var.replicas
  source      = "../service"
  name        = local.web_names[count.index]
  environment = var.environment
  service     = "web"
  image       = docker_image.web.image_id
  networks    = [docker_network.net["front"].name, docker_network.net["data"].name]

  aliases     = ["web-${count.index + 1}"]
  env         = ["APP_ENV=${var.environment}", "INSTANCE_ID=${local.web_names[count.index]}", "DB_HOST=db", "DB_NAME=notes", "DB_USER=notes_app", "DB_PASSWORD=${var.secrets["db_app"]}", "CACHE_ENABLED=${local.production}", "REDIS_HOST=cache", "REDIS_PASSWORD=${var.secrets["redis"]}", "MINIO_URL=http://minio:9000"]
  healthcheck = ["CMD", "python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:5000/ready', timeout=5)"]
  wait        = true
  read_only   = true
  tmpfs       = { "/tmp" = "rw,noexec,nosuid,size=64m" }
  restart     = local.common_restart
  memory      = 192
  depends_on  = [module.db, module.redis, module.minio, terraform_data.seed]
}
module "lb" {
  source      = "../service"
  name        = "${local.prefix}-lb"
  environment = var.environment
  service     = "lb"
  image       = docker_image.services["nginx"].image_id
  networks    = [docker_network.net["front"].name, docker_network.net["monitor"].name]

  aliases     = ["lb"]
  ports       = { "8080" = var.ports["web"] }
  uploads     = { "/etc/nginx/nginx.conf" = templatefile("${path.module}/templates/nginx.conf.tftpl", { web_names = local.web_names, environment = var.environment }) }
  healthcheck = ["CMD-SHELL", "wget -q -O /dev/null http://127.0.0.1:8082/health"]
  wait        = true
  restart     = local.common_restart
  memory      = 128
  depends_on  = [module.web]
}

resource "terraform_data" "seed" {
  triggers_replace = [module.minio.id, docker_image.web.image_id]
  provisioner "local-exec" {
    working_dir = local.root
    command     = "python3 scripts/lab.py seed ${var.environment}"
  }
}
