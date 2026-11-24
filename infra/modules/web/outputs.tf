output "id" {
  description = "ID del contenidor web."
  value       = docker_container.web.id
}
output "name" {
  description = "Nom del contenidor web."
  value       = docker_container.web.name
}
