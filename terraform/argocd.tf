variable "argocd_chart_version" {
  type        = string
  description = "argo/argo-cd chart version (from: helm search repo argo/argo-cd)"
}

resource "helm_release" "argocd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.argocd_chart_version
  namespace        = "argocd"
  create_namespace = true
  wait             = true
  timeout          = 600

  values = [yamlencode({
    configs = {
      params = {
        # TLS will terminate at the Gateway (step 3)
        "server.insecure" = true
      }
    }
  })]
}
