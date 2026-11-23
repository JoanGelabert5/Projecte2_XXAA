module "environment" {
  source                = "../../modules/environment"
  environment           = var.environment
  replicas              = var.replicas
  ports                 = var.ports
  cpu_threshold         = var.cpu_threshold
  memory_threshold      = var.memory_threshold
  error_ratio_threshold = var.error_ratio_threshold
  alert_for             = var.alert_for
  secrets               = var.secrets
  gmail_enabled         = var.gmail_enabled
  alert_email           = var.alert_email
}
