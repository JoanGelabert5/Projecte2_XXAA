output "urls" {
  value = {
    web          = "http://127.0.0.1:8081"
    grafana      = "http://127.0.0.1:3001"
    prometheus   = "http://127.0.0.1:9091"
    alertmanager = "http://127.0.0.1:9094"
    minio        = "http://127.0.0.1:9101"
    mailpit      = "http://127.0.0.1:8026"
  }
}
