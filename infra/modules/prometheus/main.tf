locals {
  env = sensitive([])
  uploads = sensitive({
    "/etc/prometheus/prometheus.yml" = templatefile("${path.module}/templates/prometheus.yml.tftpl", {
      environment         = var.environment, web_names = var.web_names,
      alertmanager_target = var.alertmanager_target, nginx_target = var.nginx_target,
      cadvisor_target     = var.cadvisor_target, minio_target = var.minio_target,
      monitoring_targets  = var.monitoring_targets
    })
    "/etc/prometheus/alerts.yml" = templatefile("${path.module}/templates/alerts.yml.tftpl", {
      cpu      = var.cpu_threshold, memory = var.memory_threshold, errors = var.error_ratio_threshold,
      duration = var.alert_for, replicas = var.expected_replicas
    })
  })
  healthcheck = ["CMD-SHELL", "wget -q -O /dev/null http://127.0.0.1:9090/-/healthy"]
}

resource "docker_container" "prometheus" {
  name          = var.name
  image         = var.image
  env           = local.env
  command       = ["--config.file=/etc/prometheus/prometheus.yml", "--storage.tsdb.path=/prometheus", "--storage.tsdb.retention.time=${var.retention_time}", "--storage.tsdb.retention.size=${var.retention_size}"]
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
    value = "prometheus"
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
    internal = 9090
    external = var.host_port
    ip       = var.bind_address
  }
  volumes {
    container_path = "/prometheus"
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
