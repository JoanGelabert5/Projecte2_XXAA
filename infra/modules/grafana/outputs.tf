output "id" {
  description = "ID del contenidor grafana."
  value       = docker_container.grafana.id
}
output "name" {
  description = "Nom del contenidor grafana."
  value       = docker_container.grafana.name
}
