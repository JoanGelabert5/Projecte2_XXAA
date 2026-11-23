variable "environment" {
  type = string
}
variable "replicas" {
  type = number
}
variable "ports" {
  type = map(number)
}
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
variable "gmail_enabled" {
  type    = bool
  default = false
}
variable "alert_email" {
  type    = string
  default = "joangelabert5@gmail.com"
}
