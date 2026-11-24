output "id" {
  description = "ID del contenidor mailpit."
  value       = docker_container.mailpit.id
}
output "name" {
  description = "Nom del contenidor mailpit."
  value       = docker_container.mailpit.name
}
