variable "cpu_threshold" {
  type    = number
  default = 80
}
variable "memory_threshold" {
  type    = number
  default = 85
}
variable "error_ratio_threshold" {
  type    = number
  default = 0.10
}
variable "alert_for" {
  type    = string
  default = "1m"
}
variable "secrets" {
  type      = map(string)
  sensitive = true
}
variable "alert_email" {
  type    = string
  default = "joangelabert5@gmail.com"
}

variable "smtp_enabled" {
  description = "Envia també per Gmail; Mailpit continua rebent una còpia local."
  type        = bool
  default     = false
}
variable "smtp_username" {
  description = "Compte Gmail emissor; la clau d'aplicació és secrets.smtp."
  type        = string
  default     = ""
}
