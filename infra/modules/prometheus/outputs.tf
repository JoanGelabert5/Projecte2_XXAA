output "id" {
  description = "ID del contenidor prometheus."
  value       = docker_container.prometheus.id
}
output "name" {
  description = "Nom del contenidor prometheus."
  value       = docker_container.prometheus.name
}
