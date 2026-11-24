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
  default     = ["db"]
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
variable "database" {
  description = "Nom de la base de dades que inicialitza PostgreSQL."
  type        = string
  default     = "app"
}
variable "admin_user" {
  description = "Nom de l’usuari administrador."
  type        = string
  default     = "postgres"
}
variable "app_user" {
  description = "Usuari de l’aplicació, disponible com DB_USER al script d’inicialització."
  type        = string
  default     = "app"
}
variable "admin_password" {
  description = "Contrasenya de l’administrador; un volum ja inicialitzat pot requerir rotació explícita."
  type        = string
  sensitive   = true
}
variable "app_password" {
  description = "Contrasenya de l’usuari de l’aplicació, disponible com DB_PASSWORD al script inicial."
  type        = string
  sensitive   = true
}
variable "init_script" {
  description = "Script SQL/shell d’inicialització; només s’executa amb un volum buit."
  type        = string
}
variable "healthcheck_query" {
  description = "Consulta SQL executada pel healthcheck amb l’usuari de l’aplicació."
  type        = string
  default     = "SELECT 1"
}
