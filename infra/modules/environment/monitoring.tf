locals {
  monitor_net       = docker_network.net["monitor"].name
  prometheus_config = templatefile("${path.module}/templates/prometheus.yml.tftpl", { environment = var.environment, web_names = local.web_names })
  alert_config = yamlencode({
    global = { resolve_timeout = "1m" }
    route  = { receiver = "email", group_by = ["alertname", "environment"], group_wait = "10s", group_interval = "30s", repeat_interval = "4h" }
    receivers = [{ name = "email", email_configs = [merge({ to = var.alert_email, send_resolved = true }, var.gmail_enabled ? {
      from = var.alert_email, smarthost = "smtp.gmail.com:587", auth_username = var.alert_email, auth_password_file = "/run/secrets/smtp_password", require_tls = true
    } : { from = "alertes@xxaa2.local", smarthost = "mailpit:1025", require_tls = false })] }]
  })
}
module "prometheus" {
  source      = "../service"
  name        = "${local.prefix}-prometheus"
  environment = var.environment
  service     = "prometheus"
  image       = docker_image.services["prometheus"].image_id
  networks    = [local.monitor_net, docker_network.net["front"].name, docker_network.net["data"].name]
  aliases     = ["prometheus"]
  command     = ["--config.file=/etc/prometheus/prometheus.yml", "--storage.tsdb.path=/prometheus", "--storage.tsdb.retention.time=7d", "--storage.tsdb.retention.size=512MB"]
  uploads = {
    "/etc/prometheus/prometheus.yml" = local.prometheus_config
    "/etc/prometheus/alerts.yml"     = templatefile("${path.module}/templates/alerts.yml.tftpl", { cpu = var.cpu_threshold, memory = var.memory_threshold, errors = var.error_ratio_threshold, duration = var.alert_for, replicas = var.replicas })
  }
  mounts      = [{ target = "/prometheus", source = docker_volume.data["prometheus"].name }]
  ports       = { "9090" = var.ports["prometheus"] }
  healthcheck = ["CMD-SHELL", "wget -q -O /dev/null http://127.0.0.1:9090/-/healthy"]
  memory      = 512
}
module "loki" {
  source      = "../service"
  name        = "${local.prefix}-loki"
  environment = var.environment
  service     = "loki"
  image       = docker_image.services["loki"].image_id
  networks    = [local.monitor_net]
  aliases     = ["loki"]
  command     = ["-config.file=/etc/loki/config.yml"]
  uploads     = { "/etc/loki/config.yml" = file("${path.module}/templates/loki.yml") }
  mounts      = [{ target = "/loki", source = docker_volume.data["loki"].name }]
  memory      = 384
}
module "socket_proxy" {
  source      = "../service"
  name        = "${local.prefix}-socket-proxy"
  environment = var.environment
  service     = "socket-proxy"
  image       = docker_image.services["socket_proxy"].image_id
  networks    = [docker_network.net["docker_api"].name]
  aliases     = ["socket-proxy"]
  env         = ["CONTAINERS=1", "INFO=1", "POST=0", "LOG_LEVEL=warning"]
  mounts      = [{ target = "/var/run/docker.sock", source = "/var/run/docker.sock", bind = true, read_only = true }]
  memory      = 64
}
module "alloy" {
  source      = "../service"
  name        = "${local.prefix}-alloy"
  environment = var.environment
  service     = "alloy"
  image       = docker_image.services["alloy"].image_id
  networks    = [local.monitor_net, docker_network.net["docker_api"].name]
  aliases     = ["alloy"]
  command     = ["run", "--server.http.listen-addr=0.0.0.0:12345", "--storage.path=/var/lib/alloy/data", "/etc/alloy/config.alloy"]
  uploads     = { "/etc/alloy/config.alloy" = templatefile("${path.module}/templates/config.alloy.tftpl", { environment = var.environment }) }
  mounts      = [{ target = "/var/lib/alloy/data", source = docker_volume.data["alloy"].name }]
  memory      = 256
}
module "grafana" {
  source      = "../service"
  name        = "${local.prefix}-grafana"
  environment = var.environment
  service     = "grafana"
  image       = docker_image.services["grafana"].image_id
  networks    = [local.monitor_net]
  aliases     = ["grafana"]
  env         = ["GF_SECURITY_ADMIN_USER=admin", "GF_SECURITY_ADMIN_PASSWORD=${var.secrets["grafana"]}", "GF_USERS_ALLOW_SIGN_UP=false", "GF_ANALYTICS_REPORTING_ENABLED=false", "GF_ANALYTICS_CHECK_FOR_UPDATES=false", "GF_DASHBOARDS_DEFAULT_HOME_DASHBOARD_PATH=/etc/grafana/dashboards/xxaa2.json"]
  uploads = {
    "/etc/grafana/provisioning/datasources/sources.yml" = file("${path.module}/templates/datasources.yml")
    "/etc/grafana/provisioning/dashboards/default.yml"  = file("${path.module}/templates/dashboards.yml")
    "/etc/grafana/dashboards/xxaa2.json"                = file("${local.root}/config/dashboard.json")
  }
  # Dashboard fora del volum de dades perquè upload no quedi ocult pel muntatge.
  command     = null
  mounts      = [{ target = "/var/lib/grafana", source = docker_volume.data["grafana"].name }]
  ports       = { "3000" = var.ports["grafana"] }
  healthcheck = ["CMD-SHELL", "wget -q -O /dev/null http://127.0.0.1:3000/api/health"]
  memory      = 384
}
module "cadvisor" {
  source      = "../service"
  name        = "${local.prefix}-cadvisor"
  environment = var.environment
  service     = "cadvisor"
  image       = docker_image.services["cadvisor"].image_id
  networks    = [local.monitor_net]
  aliases     = ["cadvisor"]
  privileged  = true
  command     = ["--docker_only=true", "--housekeeping_interval=10s", "--store_container_labels=true", "--disable_metrics=disk,diskIO,network,tcp,udp,percpu,sched,process,hugetlb,resctrl,cpuset,advtcp,memory_numa"]
  mounts = [
    { target = "/rootfs", source = "/", bind = true, read_only = true },
    { target = "/var/run", source = "/var/run", bind = true, read_only = true },
    { target = "/sys", source = "/sys", bind = true, read_only = true },
    { target = "/var/lib/docker", source = "/var/lib/docker", bind = true, read_only = true }
  ]
  memory = 256
}
module "mailpit" {
  source      = "../service"
  name        = "${local.prefix}-mailpit"
  environment = var.environment
  service     = "mailpit"
  image       = docker_image.services["mailpit"].image_id
  networks    = [local.monitor_net]
  aliases     = ["mailpit"]
  env         = ["MP_MAX_MESSAGES=100"]
  ports       = { "8025" = var.ports["mailpit"] }
  memory      = 96
}
module "alertmanager" {
  source      = "../service"
  name        = "${local.prefix}-alertmanager"
  environment = var.environment
  service     = "alertmanager"
  image       = docker_image.services["alertmanager"].image_id
  networks    = [local.monitor_net]
  aliases     = ["alertmanager"]
  command     = ["--config.file=/etc/alertmanager/alertmanager.yml", "--storage.path=/alertmanager", "--cluster.listen-address="]
  uploads     = { "/etc/alertmanager/alertmanager.yml" = local.alert_config }
  mounts = [
    { target = "/alertmanager", source = docker_volume.data["alertmanager"].name },
    { target = "/run/secrets/smtp_password", source = "${local.root}/.secrets/smtp_password", bind = true, read_only = true }
  ]
  # El fitxer té mode 600; uid 0 només per llegir el secret local, sense ports privilegiats.
  user        = "0:0"
  ports       = { "9093" = var.ports["alertmanager"] }
  healthcheck = ["CMD-SHELL", "wget -q -O /dev/null http://127.0.0.1:9093/-/healthy"]
  memory      = 96
}
