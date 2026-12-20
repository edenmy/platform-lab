output "kubeconfig_path" { value = kind_cluster.this.kubeconfig_path }
output "endpoint"        { value = kind_cluster.this.endpoint }
output "argocd_url" { value = "https://${local.argocd_host}" }
