locals {
  env         = sensitive(["POSTGRES_DB=${var.database}", "POSTGRES_USER=${var.admin_user}", "POSTGRES_PASSWORD=${var.admin_password}", "DB_USER=${var.app_user}", "DB_PASSWORD=${var.app_password}"])
  uploads     = sensitive({ "/docker-entrypoint-initdb.d/01-init.sh" = var.init_script })
  healthcheck = ["CMD-SHELL", "PGPASSWORD=\"$DB_PASSWORD\" psql -h 127.0.0.1 -U \"$DB_USER\" -d \"$POSTGRES_DB\" -v ON_ERROR_STOP=1 -c '${var.healthcheck_query}' >/dev/null"]
}

resource "docker_container" "postgresql" {
  name          = var.name
  image         = var.image
  env           = local.env
  restart       = var.restart
  memory        = var.memory
  memory_swap   = var.memory * 2
  privileged    = false
  read_only     = false
  tmpfs         = {}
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
    value = "db"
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

  volumes {
    container_path = "/var/lib/postgresql/data"
    volume_name    = var.volume_name
    read_only      = false
  }
  dynamic "upload" {
    for_each = nonsensitive(toset(keys(local.uploads)))
    content {
      file    = upload.value
      content = local.uploads[upload.value]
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
