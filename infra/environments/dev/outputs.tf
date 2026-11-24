output "urls" {
  value = {
    web          = "http://127.0.0.1:8080"
    grafana      = "http://127.0.0.1:3000"
    prometheus   = "http://127.0.0.1:9090"
    alertmanager = "http://127.0.0.1:9093"
    minio        = "http://127.0.0.1:9001"
    mailpit      = "http://127.0.0.1:8025"
  }
}
