locals {
  monitor_net = docker_network.net["monitor"].name
}
module "prometheus" {
  source                = "../../modules/prometheus"
  name                  = "${local.prefix}-prometheus"
  environment           = "prod"
  image                 = docker_image.services["prometheus"].image_id
  networks              = [local.monitor_net, docker_network.net["front"].name, docker_network.net["data"].name]
  volume_name           = docker_volume.data["prometheus"].name
  host_port             = 9091
  web_names             = local.web_names
  cpu_threshold         = var.cpu_threshold
  memory_threshold      = var.memory_threshold
  error_ratio_threshold = var.error_ratio_threshold
  alert_for             = var.alert_for
  expected_replicas     = 3
}
module "loki" {
  source      = "../../modules/loki"
  name        = "${local.prefix}-loki"
  environment = "prod"
  image       = docker_image.services["loki"].image_id
  networks    = [local.monitor_net]
  volume_name = docker_volume.data["loki"].name
}
module "socket_proxy" {
  source      = "../../modules/socket_proxy"
  name        = "${local.prefix}-socket-proxy"
  environment = "prod"
  image       = docker_image.services["socket_proxy"].image_id
  networks    = [docker_network.net["docker_api"].name]
}
module "alloy" {
  source      = "../../modules/alloy"
  name        = "${local.prefix}-alloy"
  environment = "prod"
  image       = docker_image.services["alloy"].image_id
  networks    = [local.monitor_net, docker_network.net["docker_api"].name]
  volume_name = docker_volume.data["alloy"].name
}
module "grafana" {
  source         = "../../modules/grafana"
  name           = "${local.prefix}-grafana"
  environment    = "prod"
  image          = docker_image.services["grafana"].image_id
  networks       = [local.monitor_net]
  volume_name    = docker_volume.data["grafana"].name
  host_port      = 3001
  admin_password = var.secrets["grafana"]
  dashboard_json = file("${local.root}/config/dashboard.json")
}
module "cadvisor" {
  source      = "../../modules/cadvisor"
  name        = "${local.prefix}-cadvisor"
  environment = "prod"
  image       = docker_image.services["cadvisor"].image_id
  networks    = [local.monitor_net]
}
module "mailpit" {
  source      = "../../modules/mailpit"
  name        = "${local.prefix}-mailpit"
  environment = "prod"
  image       = docker_image.services["mailpit"].image_id
  networks    = [local.monitor_net]
  volume_name = docker_volume.data["mailpit"].name
  host_port   = 8026
}
module "alertmanager" {
  source        = "../../modules/alertmanager"
  name          = "${local.prefix}-alertmanager"
  environment   = "prod"
  image         = docker_image.services["alertmanager"].image_id
  networks      = [local.monitor_net]
  volume_name   = docker_volume.data["alertmanager"].name
  host_port     = 9094
  alert_email   = var.alert_email
  smtp_enabled  = var.smtp_enabled
  smtp_username = var.smtp_username
  smtp_password = var.smtp_enabled ? var.secrets["smtp"] : ""
}

# Nginx OSS exposa stub_status; l'exporter oficial el tradueix a Prometheus.
# Imatge mínima sense shell: la salut es comprova amb up i nginx_up a Prometheus.
module "nginx_exporter" {
  source      = "../../modules/nginx_exporter"
  name        = "${local.prefix}-nginx-exporter"
  environment = "prod"
  image       = docker_image.services["nginx_exporter"].image_id
  networks    = [local.monitor_net]
}
