locals {
  env = sensitive([])
  uploads = sensitive({ "/etc/alertmanager/alertmanager.yml" = templatefile("${path.module}/templates/alertmanager.yml.tftpl", {
    alert_email    = var.alert_email, smtp_enabled = var.smtp_enabled,
    smtp_username  = var.smtp_username, smtp_password = var.smtp_password,
    smtp_smarthost = var.smtp_smarthost, smtp_server_name = var.smtp_server_name,
    mailpit_target = var.mailpit_target, local_from = var.local_from
  }) })
  healthcheck = ["CMD-SHELL", "wget -q -O /dev/null http://127.0.0.1:9093/-/healthy"]
}

resource "docker_container" "alertmanager" {
  name          = var.name
  image         = var.image
  env           = local.env
  command       = ["--config.file=/etc/alertmanager/alertmanager.yml", "--storage.path=/alertmanager", "--cluster.listen-address="]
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
    value = "alertmanager"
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
    internal = 9093
    external = var.host_port
    ip       = var.bind_address
  }
  volumes {
    container_path = "/alertmanager"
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
