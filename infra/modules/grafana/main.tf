locals {
  env = sensitive(["GF_SECURITY_ADMIN_USER=${var.admin_user}", "GF_SECURITY_ADMIN_PASSWORD=${var.admin_password}", "GF_USERS_ALLOW_SIGN_UP=false", "GF_ANALYTICS_REPORTING_ENABLED=false", "GF_ANALYTICS_CHECK_FOR_UPDATES=false", "GF_DASHBOARDS_DEFAULT_HOME_DASHBOARD_PATH=/etc/grafana/dashboards/xxaa2.json"])
  uploads = sensitive({
    "/etc/grafana/provisioning/datasources/sources.yml" = templatefile("${path.module}/templates/datasources.yml.tftpl", { prometheus_url = var.prometheus_url, loki_url = var.loki_url })
    "/etc/grafana/provisioning/dashboards/default.yml"  = file("${path.module}/templates/dashboards.yml")
    "/etc/grafana/dashboards/xxaa2.json"                = var.dashboard_json
  })
  healthcheck = ["CMD-SHELL", "wget -q -O /dev/null http://127.0.0.1:3000/api/health"]
}

resource "docker_container" "grafana" {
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
    value = "grafana"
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
    internal = 3000
    external = var.host_port
    ip       = var.bind_address
  }
  volumes {
    container_path = "/var/lib/grafana"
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
