output "urls" {
  value = { for service, port in var.ports : service => "http://127.0.0.1:${port}"
  }
}
