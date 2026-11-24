locals {
  env         = sensitive(["APP_ENV=${var.environment}", "INSTANCE_ID=${var.instance_id}", "DB_HOST=${var.database_host}", "DB_NAME=${var.database_name}", "DB_USER=${var.database_user}", "DB_PASSWORD=${var.database_password}", "CACHE_ENABLED=${var.cache_enabled}", "REDIS_HOST=${var.redis_host}", "REDIS_PASSWORD=${var.redis_password}", "MINIO_URL=${var.minio_url}"])
  healthcheck = ["CMD", "python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:5000/ready', timeout=5)"]
}

resource "docker_container" "web" {
  name          = var.name
  image         = var.image
  env           = local.env
  restart       = var.restart
  memory        = var.memory
  memory_swap   = var.memory * 2
  privileged    = false
  read_only     = true
  tmpfs         = { "/tmp" = "rw,noexec,nosuid,size=64m" }
  security_opts = ["no-new-privileges:true"]
  log_driver    = "json-file"
  log_opts      = var.log_options
  wait          = true
  wait_timeout  = 180
  labels {
    label = "xxaa.project"
    value = var.project
  }
  labels {
    label = "xxaa.environment"
    value = var.environment
  }
  labels {
    label = "xxaa.service"
    value = "web"
  }
  # Docker no actualitza el healthcheck amb ContainerUpdate; el hash força recreació.
  labels {
    label = "xxaa.healthcheck"
    value = substr(sha256(jsonencode(local.healthcheck)), 0, 16)
  }
  dynamic "networks_advanced" {
    for_each = toset(var.networks)
    content {
      name    = networks_advanced.value
      aliases = var.aliases
    }
  }

  healthcheck {
    test         = local.healthcheck
    interval     = "10s"
    timeout      = "8s"
    retries      = 3
    start_period = "30s"
  }
}
