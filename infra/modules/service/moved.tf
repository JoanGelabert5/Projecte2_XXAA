# Conserva els contenidors creats amb el nom intern anterior.
moved {
  from = docker_container.this
  to   = docker_container.service
}
