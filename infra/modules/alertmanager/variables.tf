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
  default     = ["alertmanager"]
}
variable "restart" {
  description = "Política de reinici de Docker."
  type        = string
  default     = "no"
}
variable "memory" {
  description = "Límit de memòria del contenidor, en MiB."
  type        = number
  default     = 96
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
  default     = 9093
}
variable "bind_address" {
  description = "Adreça del host on publicar la interfície."
  type        = string
  default     = "127.0.0.1"
}
variable "alert_email" {
  description = "Adreça destinatària de les notificacions."
  type        = string
}
variable "smtp_enabled" {
  description = "Activa la còpia per SMTP extern a més de la captura local a Mailpit."
  type        = bool
  default     = false
}
variable "smtp_username" {
  description = "Usuari d’autenticació SMTP i adreça remitent de la còpia externa."
  type        = string
  default     = ""
}
variable "smtp_password" {
  description = "Contrasenya SMTP externa (a Gmail, contrasenya d’aplicació)."
  type        = string
  default     = ""
  sensitive   = true
}
variable "smtp_smarthost" {
  description = "Servidor SMTP extern en format host:port amb STARTTLS obligatori."
  type        = string
  default     = "smtp.gmail.com:587"
}
variable "smtp_server_name" {
  description = "Nom del servidor que ha de validar el certificat TLS SMTP."
  type        = string
  default     = "smtp.gmail.com"
}
variable "mailpit_target" {
  description = "Adreça host:port del servidor SMTP de captura local sense TLS."
  type        = string
  default     = "mailpit:1025"
}
variable "local_from" {
  description = "Adreça remitent de la còpia local."
  type        = string
  default     = "alertes@xxaa2.local"
}
