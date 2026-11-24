output "id" {
  description = "ID del contenidor minio."
  value       = docker_container.minio.id
}
output "name" {
  description = "Nom del contenidor minio."
  value       = docker_container.minio.name
}
