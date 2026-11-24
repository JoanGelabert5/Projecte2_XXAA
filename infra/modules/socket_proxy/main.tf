locals {
  env         = sensitive(["CONTAINERS=1", "NETWORKS=1", "INFO=1", "POST=0", "LOG_LEVEL=warning"])
  healthcheck = ["CMD", "/usr/bin/wget", "-q", "-O", "/dev/null", "http://127.0.0.1:2375/_ping"]
  mounts      = [{ target = "/var/run/docker.sock", source = var.docker_socket_path, bind = true, read_only = true }]
}

resource "docker_container" "socket_proxy" {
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
    value = "socket-proxy"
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

  dynamic "volumes" {
    for_each = local.mounts
    content {
      container_path = volumes.value.target
      volume_name    = try(volumes.value.bind, false) ? null : volumes.value.source
      host_path      = try(volumes.value.bind, false) ? volumes.value.source : null
      read_only      = try(volumes.value.read_only, false)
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
