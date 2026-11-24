locals {
  root      = abspath("${path.module}/../../..")
  prefix    = "xxaa2-prod"
  web_names = [for i in range(3) : "${local.prefix}-web-${i + 1}"]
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
  name = "xxaa2-web:prod"
  build {
    context = local.root
    tag     = ["xxaa2-web:prod"]
  }
  triggers     = { source = sha256(join("", [for f in concat(tolist(fileset(local.root, "app/**")), tolist(fileset(local.root, "assets/**")), tolist(fileset(local.root, "tests/**")), ["Dockerfile", "requirements.txt", "scripts/seed_storage.py"]) : filesha256("${local.root}/${f}") if !strcontains(f, "__pycache__") && !endswith(f, ".pyc")])) }
  keep_locally = true
}
resource "docker_image" "minio" {
  name = "xxaa2-minio:prod"
  build {
    context    = "${local.root}/config"
    dockerfile = "minio.Dockerfile"
    tag        = ["xxaa2-minio:prod"]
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
    value = "prod"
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
    value = "prod"
  }
  # Un destroy exigeix retirar expressament aquesta protecció.
  lifecycle { prevent_destroy = true }
}
module "postgresql" {
  source            = "../../modules/postgresql"
  name              = "${local.prefix}-db"
  environment       = "prod"
  image             = docker_image.services["postgres"].image_id
  networks          = [docker_network.net["data"].name]
  volume_name       = docker_volume.data["postgres"].name
  database          = "notes"
  app_user          = "notes_app"
  admin_password    = var.secrets["db_admin"]
  app_password      = var.secrets["db_app"]
  init_script       = file("${local.root}/db/init.sh")
  healthcheck_query = "SELECT 1 FROM notes LIMIT 1"
  restart           = "unless-stopped"
}
module "redis" {
  source      = "../../modules/redis"
  name        = "${local.prefix}-redis"
  environment = "prod"
  image       = docker_image.services["redis"].image_id
  networks    = [docker_network.net["data"].name]
  password    = var.secrets["redis"]
  restart     = "unless-stopped"
}
module "minio" {
  source        = "../../modules/minio"
  name          = "${local.prefix}-minio"
  environment   = "prod"
  image         = docker_image.minio.image_id
  networks      = [docker_network.net["data"].name, docker_network.net["monitor"].name]
  volume_name   = docker_volume.data["minio"].name
  host_port     = 9101
  root_password = var.secrets["minio"]
  restart       = "unless-stopped"
}
module "web" {
  count             = 3
  source            = "../../modules/web"
  name              = local.web_names[count.index]
  environment       = "prod"
  image             = docker_image.web.image_id
  networks          = [docker_network.net["front"].name, docker_network.net["data"].name]
  database_name     = "notes"
  database_user     = "notes_app"
  database_password = var.secrets["db_app"]
  redis_password    = var.secrets["redis"]
  cache_enabled     = true
  instance_id       = local.web_names[count.index]
  aliases           = ["web-${count.index + 1}"]
  restart           = "unless-stopped"
  depends_on        = [module.postgresql, module.redis, module.minio, terraform_data.seed]
}
module "nginx" {
  source      = "../../modules/nginx"
  name        = "${local.prefix}-lb"
  environment = "prod"
  image       = docker_image.services["nginx"].image_id
  networks    = [docker_network.net["front"].name, docker_network.net["monitor"].name]
  host_port   = 8081
  web_names   = local.web_names
  restart     = "unless-stopped"
  depends_on  = [module.web]
}

resource "terraform_data" "seed" {
  triggers_replace = [module.minio.id, docker_image.web.image_id]
  provisioner "local-exec" {
    working_dir = local.root
    command     = "python3 scripts/lab.py seed prod"
  }
}
