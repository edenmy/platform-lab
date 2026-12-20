terraform {
  required_version = ">= 1.6"
  required_providers {
    kind    = { source = "tehcyx/kind",     version = ">= 0.4" }
    helm    = { source = "hashicorp/helm",  version = "~> 3.2" }
    kubectl = { source = "alekc/kubectl",   version = ">= 2.1" }
    tls     = { source = "hashicorp/tls",   version = ">= 4.0" }
  }
}

provider "kind" {}

provider "helm" {
  kubernetes = {
    config_path = kind_cluster.this.kubeconfig_path
  }
}

provider "kubectl" {
  config_path      = kind_cluster.this.kubeconfig_path
  load_config_file = true
}
