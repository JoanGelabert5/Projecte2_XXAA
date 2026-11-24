locals {
  env         = sensitive(["REDIS_PASSWORD=${var.password}", "REDISCLI_AUTH=${var.password}"])
  healthcheck = ["CMD-SHELL", "redis-cli ping | grep -qx PONG"]
}

resource "docker_container" "redis" {
  name          = var.name
  image         = var.image
  env           = local.env
  command       = ["sh", "-c", "exec redis-server --save '' --appendonly no --maxmemory ${var.cache_memory_mb}mb --maxmemory-policy allkeys-lru --requirepass \"$REDIS_PASSWORD\""]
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
    value = "redis"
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
