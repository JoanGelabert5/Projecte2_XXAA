# Migració de les adreces antigues; conserva els recursos Docker existents.

moved {
  from = module.environment.docker_image.services
  to   = docker_image.services
}

moved {
  from = module.environment.docker_image.web
  to   = docker_image.web
}

moved {
  from = module.environment.docker_image.minio
  to   = docker_image.minio
}

moved {
  from = module.environment.docker_network.net
  to   = docker_network.net
}

moved {
  from = module.environment.docker_volume.data
  to   = docker_volume.data
}

moved {
  from = module.environment.terraform_data.seed
  to   = terraform_data.seed
}

moved {
  from = module.environment.module.db
  to   = module.db
}

moved {
  from = module.environment.module.redis[0]
  to   = module.redis
}

moved {
  from = module.environment.module.minio
  to   = module.minio
}

moved {
  from = module.environment.module.web
  to   = module.web
}

moved {
  from = module.environment.module.lb
  to   = module.lb
}

moved {
  from = module.environment.module.prometheus
  to   = module.prometheus
}

moved {
  from = module.environment.module.loki
  to   = module.loki
}

moved {
  from = module.environment.module.socket_proxy
  to   = module.socket_proxy
}

moved {
  from = module.environment.module.alloy
  to   = module.alloy
}

moved {
  from = module.environment.module.grafana
  to   = module.grafana
}

moved {
  from = module.environment.module.cadvisor
  to   = module.cadvisor
}

moved {
  from = module.environment.module.mailpit
  to   = module.mailpit
}

moved {
  from = module.environment.module.alertmanager
  to   = module.alertmanager
}

moved {
  from = module.environment.module.nginx_exporter
  to   = module.nginx_exporter
}

moved {
  from = module.db
  to   = module.postgresql
}

moved {
  from = module.lb
  to   = module.nginx
}
