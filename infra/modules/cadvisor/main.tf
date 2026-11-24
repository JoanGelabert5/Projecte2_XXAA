locals {
  env         = sensitive([])
  healthcheck = []
  mounts = [
    { target = "/rootfs", source = var.host_root, bind = true, read_only = true },
    { target = "/var/run", source = var.host_run, bind = true, read_only = true },
    { target = "/sys", source = var.host_sys, bind = true, read_only = true },
    { target = "/var/lib/docker", source = var.docker_data_root, bind = true, read_only = true }
  ]
}

resource "docker_container" "cadvisor" {
  name          = var.name
  image         = var.image
  env           = local.env
  command       = ["--docker_only=true", "--housekeeping_interval=10s", "--store_container_labels=true", "--disable_metrics=disk,diskIO,network,tcp,udp,percpu,sched,process,hugetlb,resctrl,cpuset,advtcp,memory_numa"]
  restart       = var.restart
  memory        = var.memory
  memory_swap   = var.memory * 2
  privileged    = true
  read_only     = false
  tmpfs         = {}
  security_opts = ["label=disable"]
  log_driver    = "json-file"
  log_opts      = var.log_options
  wait          = false
  wait_timeout  = 180
  labels {
    label = "xxaa.project"
    value = var.project
  }
  labels {
    label = "xxaa.environment"
    value = var.environment
  }
  labels {
    label = "xxaa.service"
    value = "cadvisor"
  }
  # Docker no actualitza el healthcheck amb ContainerUpdate; el hash força recreació.
  labels {
    label = "xxaa.healthcheck"
    value = substr(sha256(jsonencode(local.healthcheck)), 0, 16)
  }
  dynamic "networks_advanced" {
    for_each = toset(var.networks)
    content {
      name    = networks_advanced.value
      aliases = var.aliases
    }
  }

  dynamic "volumes" {
    for_each = local.mounts
    content {
      container_path = volumes.value.target
      volume_name    = try(volumes.value.bind, false) ? null : volumes.value.source
      host_path      = try(volumes.value.bind, false) ? volumes.value.source : null
      read_only      = try(volumes.value.read_only, false)
    }
  }

}
