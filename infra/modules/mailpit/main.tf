locals {
  env         = sensitive(["MP_MAX_MESSAGES=${var.max_messages}", "MP_DATABASE=/data/mailpit.db"])
  healthcheck = []
}

resource "docker_container" "mailpit" {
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
    value = "mailpit"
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
    internal = 8025
    external = var.host_port
    ip       = var.bind_address
  }
  volumes {
    container_path = "/data"
    volume_name    = var.volume_name
    read_only      = false
  }

}
