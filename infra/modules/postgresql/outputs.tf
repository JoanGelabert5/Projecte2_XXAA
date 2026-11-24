output "id" {
  description = "ID del contenidor postgresql."
  value       = docker_container.postgresql.id
}
output "name" {
  description = "Nom del contenidor postgresql."
  value       = docker_container.postgresql.name
}
