# Compatibilitat amb les adreces anteriors del contenidor.
moved {
  from = docker_container.this
  to   = docker_container.service
}
moved {
  from = docker_container.service
  to   = docker_container.nginx_exporter
}
