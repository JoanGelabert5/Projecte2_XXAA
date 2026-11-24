output "id" {
  description = "ID del contenidor socket_proxy."
  value       = docker_container.socket_proxy.id
}
output "name" {
  description = "Nom del contenidor socket_proxy."
  value       = docker_container.socket_proxy.name
}
