locals {
  env         = sensitive([])
  uploads     = sensitive({ "/etc/loki/config.yml" = var.config_content != null ? var.config_content : file("${path.module}/templates/loki.yml") })
  healthcheck = ["CMD", "/busybox/wget", "-q", "-O", "/dev/null", "http://127.0.0.1:3100/ready"]
}

resource "docker_container" "loki" {
  name          = var.name
  image         = var.image
  env           = local.env
  command       = ["-config.file=/etc/loki/config.yml"]
  restart       = var.restart
  memory        = var.memory
  memory_swap   = var.memory * 2
  privileged    = false
  read_only     = false
  tmpfs         = {}
  security_opts = ["no-new-privileges:true"]
  log_driver    = "json-file"
  log_opts      = var.log_options
  wait          = false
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
    value = "loki"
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
    container_path = "/loki"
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
