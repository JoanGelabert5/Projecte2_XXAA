output "id" {
  description = "ID del contenidor alertmanager."
  value       = docker_container.alertmanager.id
}
output "name" {
  description = "Nom del contenidor alertmanager."
  value       = docker_container.alertmanager.name
}
