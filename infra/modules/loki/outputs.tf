output "id" {
  description = "ID del contenidor loki."
  value       = docker_container.loki.id
}
output "name" {
  description = "Nom del contenidor loki."
  value       = docker_container.loki.name
}
