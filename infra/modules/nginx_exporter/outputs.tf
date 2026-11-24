output "id" {
  description = "ID del contenidor nginx_exporter."
  value       = docker_container.nginx_exporter.id
}
output "name" {
  description = "Nom del contenidor nginx_exporter."
  value       = docker_container.nginx_exporter.name
}
