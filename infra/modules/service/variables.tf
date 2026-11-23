variable "name" {
  type = string
}
variable "environment" {
  type = string
}
variable "service" {
  type = string
}
variable "image" {
  type = string
}
variable "networks" {
  type = list(string)
}
variable "aliases" {
  type    = list(string)
  default = []
}
variable "env" {
  type      = set(string)
  default   = []
  sensitive = true
}
variable "command" {
  type    = list(string)
  default = null
}
variable "entrypoint" {
  type    = list(string)
  default = null
}
variable "restart" {
  type    = string
  default = "no"
}
variable "memory" {
  type    = number
  default = 256
}
variable "user" {
  type    = string
  default = null
}
variable "privileged" {
  type    = bool
  default = false
}
variable "read_only" {
  type    = bool
  default = false
}
variable "tmpfs" {
  type    = map(string)
  default = {}
}
variable "uploads" {
  type      = map(string)
  default   = {}
  sensitive = true
}
variable "healthcheck" {
  type    = list(string)
  default = []
}
variable "wait" {
  type    = bool
  default = false
}
variable "ports" {
  type    = map(number)
  default = {}
}
variable "mounts" {
  type    = list(object({ target = string, source = string, bind = optional(bool, false), read_only = optional(bool, false) }))
  default = []
}
variable "log_options" {
  type    = map(string)
  default = { "max-size" = "10m", "max-file" = "3", "mode" = "non-blocking", "max-buffer-size" = "4m" }
}
