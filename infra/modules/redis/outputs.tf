output "id" {
  description = "ID del contenidor redis."
  value       = docker_container.redis.id
}
output "name" {
  description = "Nom del contenidor redis."
  value       = docker_container.redis.name
}
