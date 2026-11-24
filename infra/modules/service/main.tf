resource "docker_container" "service" {
  name          = var.name
  image         = var.image
  env           = var.env
  command       = var.command
  entrypoint    = var.entrypoint
  restart       = var.restart
  memory        = var.memory
  memory_swap   = var.memory * 2
  user          = var.user
  privileged    = var.privileged
  read_only     = var.read_only
  tmpfs         = var.tmpfs
  security_opts = var.privileged ? ["label=disable"] : ["no-new-privileges:true"]
  log_driver    = "json-file"
  log_opts      = var.log_options
  wait          = var.wait
  wait_timeout  = 180
  labels {
    label = "xxaa.project"
    value = "practica2"
  }
  labels {
    label = "xxaa.environment"
    value = var.environment
  }
  labels {
    label = "xxaa.service"
    value = var.service
  }
  # Docker no actualitza el healthcheck amb ContainerUpdate; el hash força recreació.
  labels {
    label = "xxaa.healthcheck"
    value = substr(sha256(jsonencode(var.healthcheck)), 0, 16)
  }
  dynamic "networks_advanced" {
    for_each = toset(var.networks)
    content {
      name    = networks_advanced.value
      aliases = var.aliases
    }
  }
  dynamic "ports" {
    for_each = var.ports
    content {
      internal = tonumber(ports.key)
      external = ports.value
      ip       = "127.0.0.1"
    }
  }
  dynamic "volumes" {
    for_each = var.mounts
    content {
      container_path = volumes.value.target
      volume_name    = volumes.value.bind ? null : volumes.value.source
      host_path      = volumes.value.bind ? volumes.value.source : null
      read_only      = volumes.value.read_only
    }
  }
  dynamic "upload" {
    for_each = nonsensitive(toset(keys(var.uploads)))
    content {
      file    = upload.value
      content = var.uploads[upload.value]
    }
  }
  dynamic "healthcheck" {
    for_each = length(var.healthcheck) == 0 ? [] : [1]
    content {
      test         = var.healthcheck
      interval     = "10s"
      timeout      = "8s"
      retries      = 3
      start_period = "30s"
    }
  }
}
