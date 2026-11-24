variable "name" {
  description = "Nom únic del contenidor Docker."
  type        = string
}
variable "environment" {
  description = "Etiqueta de l’entorn; no selecciona cap infraestructura implícitament."
  type        = string
}
variable "image" {
  description = "ID o referència de la imatge Docker preparada pel consumidor."
  type        = string
}
variable "networks" {
  description = "Noms de les xarxes Docker existents on connectar el servei."
  type        = list(string)
}
variable "project" {
  description = "Etiqueta del projecte per identificar els recursos."
  type        = string
  default     = "practica2"
}
variable "aliases" {
  description = "Àlies DNS del servei dins les xarxes."
  type        = list(string)
  default     = ["minio"]
}
variable "restart" {
  description = "Política de reinici de Docker."
  type        = string
  default     = "no"
}
variable "memory" {
  description = "Límit de memòria del contenidor, en MiB."
  type        = number
  default     = 512
}
variable "log_options" {
  description = "Opcions de rotació dels logs json-file."
  type        = map(string)
  default     = { "max-size" : "10m", "max-file" : "3", "mode" : "non-blocking", "max-buffer-size" : "4m" }
}
variable "volume_name" {
  description = "Nom del volum persistent existent; el mòdul no el crea ni l’elimina."
  type        = string
}
variable "host_port" {
  description = "Port del host per accedir a la interfície del servei."
  type        = number
  default     = 9001
}
variable "bind_address" {
  description = "Adreça del host on publicar la interfície."
  type        = string
  default     = "127.0.0.1"
}
variable "root_user" {
  description = "Usuari administrador de MinIO."
  type        = string
  default     = "xxaa_admin"
}
variable "root_password" {
  description = "Contrasenya administradora de MinIO (mínim 8 caràcters)."
  type        = string
  sensitive   = true
}
