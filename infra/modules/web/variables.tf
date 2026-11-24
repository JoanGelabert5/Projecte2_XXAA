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
  default     = []
}
variable "restart" {
  description = "Política de reinici de Docker."
  type        = string
  default     = "no"
}
variable "memory" {
  description = "Límit de memòria del contenidor, en MiB."
  type        = number
  default     = 192
}
variable "log_options" {
  description = "Opcions de rotació dels logs json-file."
  type        = map(string)
  default     = { "max-size" : "10m", "max-file" : "3", "mode" : "non-blocking", "max-buffer-size" : "4m" }
}
variable "database_name" {
  description = "Nom de la base de dades de l’aplicació web."
  type        = string
  default     = "app"
}
variable "database_user" {
  description = "Usuari limitat amb què la web accedeix a PostgreSQL."
  type        = string
  default     = "app"
}
variable "database_password" {
  description = "Contrasenya del compte PostgreSQL utilitzat per la web."
  type        = string
  sensitive   = true
}
variable "redis_password" {
  description = "Contrasenya de Redis utilitzada per la web."
  type        = string
  sensitive   = true
}
variable "database_host" {
  description = "Nom DNS del servei PostgreSQL."
  type        = string
  default     = "db"
}
variable "redis_host" {
  description = "Nom DNS del servei Redis."
  type        = string
  default     = "cache"
}
variable "minio_url" {
  description = "URL HTTP interna del magatzem d’objectes MinIO."
  type        = string
  default     = "http://minio:9000"
}
variable "cache_enabled" {
  description = "Activa l’ús de Redis; si falla, la web consulta PostgreSQL."
  type        = bool
  default     = false
}
variable "instance_id" {
  description = "Identificador que la rèplica exposa a les respostes i als logs."
  type        = string
}
