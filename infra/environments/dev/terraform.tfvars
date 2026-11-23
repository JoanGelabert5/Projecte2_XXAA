environment = "dev"
replicas    = 2
ports = {
  "web"          = 8080,
  "grafana"      = 3000,
  "prometheus"   = 9090,
  "alertmanager" = 9093,
  "minio"        = 9001,
  "mailpit"      = 8025
}
cpu_threshold         = 80
memory_threshold      = 85
error_ratio_threshold = 0.10
alert_for             = "1m"
alert_email           = "joangelabert5@gmail.com"
