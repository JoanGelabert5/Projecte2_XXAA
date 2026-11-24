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
  default     = ["socket-proxy"]
}
variable "restart" {
  description = "Política de reinici de Docker."
  type        = string
  default     = "no"
}
variable "memory" {
  description = "Límit de memòria del contenidor, en MiB."
  type        = number
  default     = 64
}
variable "log_options" {
  description = "Opcions de rotació dels logs json-file."
  type        = map(string)
  default     = { "max-size" : "10m", "max-file" : "3", "mode" : "non-blocking", "max-buffer-size" : "4m" }
}
variable "docker_socket_path" {
  description = "Ruta del socket Docker al host; s’exposa a través del proxy amb POST desactivat."
  type        = string
  default     = "/var/run/docker.sock"
}
