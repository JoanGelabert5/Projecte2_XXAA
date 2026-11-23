environment = "prod"
replicas    = 3
ports = {
  "web"          = 8081,
  "grafana"      = 3001,
  "prometheus"   = 9091,
  "alertmanager" = 9094,
  "minio"        = 9101,
  "mailpit"      = 8026
}
cpu_threshold         = 80
memory_threshold      = 85
error_ratio_threshold = 0.10
alert_for             = "1m"
alert_email           = "joangelabert5@gmail.com"
