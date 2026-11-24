terraform {
  required_version = ">= 1.7, < 2.0"
  required_providers {
    docker = { source = "kreuzwerker/docker", version = ">= 4.6.0, < 5.0" }
  }
}
