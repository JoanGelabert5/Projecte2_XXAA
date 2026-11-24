locals {
  env         = sensitive(["MINIO_ROOT_USER=${var.root_user}", "MINIO_ROOT_PASSWORD=${var.root_password}", "MINIO_PROMETHEUS_AUTH_TYPE=public"])
  healthcheck = ["CMD", "curl", "-fsS", "http://127.0.0.1:9000/minio/health/live"]
}

resource "docker_container" "minio" {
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
    value = "minio"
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
  ports {
    internal = 9001
    external = var.host_port
    ip       = var.bind_address
  }
  volumes {
    container_path = "/data"
    volume_name    = var.volume_name
    read_only      = false
  }

  healthcheck {
    test         = local.healthcheck
    interval     = "10s"
    timeout      = "8s"
    retries      = 3
    start_period = "30s"
  }
}
