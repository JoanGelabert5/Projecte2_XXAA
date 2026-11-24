output "id" {
  description = "ID del contenidor nginx."
  value       = docker_container.nginx.id
}
output "name" {
  description = "Nom del contenidor nginx."
  value       = docker_container.nginx.name
}
