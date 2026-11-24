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
  default     = ["prometheus"]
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
  default     = 9090
}
variable "bind_address" {
  description = "Adreça del host on publicar la interfície."
  type        = string
  default     = "127.0.0.1"
}
variable "web_names" {
  description = "Noms DNS de les rèpliques web que escolten al port 5000."
  type        = list(string)
}
variable "cpu_threshold" {
  description = "Percentatge d’un nucli de CPU a partir del qual s’activa la regla."
  type        = number
  default     = 80
}
variable "memory_threshold" {
  description = "Percentatge del límit de memòria a partir del qual s’activa la regla."
  type        = number
  default     = 85
}
variable "error_ratio_threshold" {
  description = "Fracció de respostes 5xx que activa la regla (0.10 significa 10%)."
  type        = number
  default     = 0.1
}
variable "alert_for" {
  description = "Durada contínua de la condició abans de passar a FIRING."
  type        = string
  default     = "1m"
}
variable "expected_replicas" {
  description = "Nombre de rèpliques accessibles esperades."
  type        = number
}
variable "retention_time" {
  description = "Retenció temporal de les mètriques de Prometheus."
  type        = string
  default     = "7d"
}
variable "retention_size" {
  description = "Límit de retenció dels blocs de Prometheus; no és una quota total de disc."
  type        = string
  default     = "512MB"
}
variable "alertmanager_target" {
  description = "Adreça host:port de l’Alertmanager que rep les alertes."
  type        = string
  default     = "alertmanager:9093"
}
variable "nginx_target" {
  description = "Adreça host:port de l’exportador de Nginx."
  type        = string
  default     = "nginx-exporter:9113"
}
variable "cadvisor_target" {
  description = "Adreça host:port de cAdvisor."
  type        = string
  default     = "cadvisor:8080"
}
variable "minio_target" {
  description = "Adreça host:port de l’API de MinIO."
  type        = string
  default     = "minio:9000"
}
variable "monitoring_targets" {
  description = "Adreces host:port dels serveis de monitorització que exposen /metrics."
  type        = list(string)
  default     = ["prometheus:9090", "loki:3100", "alloy:12345", "grafana:3000", "alertmanager:9093"]
}
