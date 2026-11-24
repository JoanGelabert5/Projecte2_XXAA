output "id" {
  description = "ID del contenidor cadvisor."
  value       = docker_container.cadvisor.id
}
output "name" {
  description = "Nom del contenidor cadvisor."
  value       = docker_container.cadvisor.name
}
