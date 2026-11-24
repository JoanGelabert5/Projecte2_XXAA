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
  default     = ["grafana"]
}
variable "restart" {
  description = "Política de reinici de Docker."
  type        = string
  default     = "no"
}
variable "memory" {
  description = "Límit de memòria del contenidor, en MiB."
  type        = number
  default     = 384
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
  default     = 3000
}
variable "bind_address" {
  description = "Adreça del host on publicar la interfície."
  type        = string
  default     = "127.0.0.1"
}
variable "admin_password" {
  description = "Contrasenya de l’administrador; un volum ja inicialitzat pot requerir rotació explícita."
  type        = string
  sensitive   = true
}
variable "admin_user" {
  description = "Nom de l’usuari administrador."
  type        = string
  default     = "admin"
}
variable "dashboard_json" {
  description = "Contingut JSON del dashboard aportat pel consumidor."
  type        = string
}
variable "prometheus_url" {
  description = "URL interna de la font de mètriques Prometheus."
  type        = string
  default     = "http://prometheus:9090"
}
variable "loki_url" {
  description = "URL interna de la font de logs Loki."
  type        = string
  default     = "http://loki:3100"
}
