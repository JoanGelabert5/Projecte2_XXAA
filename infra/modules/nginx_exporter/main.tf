locals {
  env         = sensitive([])
  healthcheck = []
}

resource "docker_container" "nginx_exporter" {
  name          = var.name
  image         = var.image
  env           = local.env
  command       = ["--nginx.scrape-uri=${var.scrape_uri}", "--nginx.timeout=3s"]
  restart       = var.restart
  memory        = var.memory
  memory_swap   = var.memory * 2
  privileged    = false
  read_only     = true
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
    value = "nginx-exporter"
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

}
