locals {
  gw_ns       = "envoy-gateway-system"
  argocd_host = "argocd.localtest.me"
}

# --- self-signed cert (prod: cert-manager) ---
resource "tls_private_key" "argocd" {
  algorithm   = "ECDSA"
  ecdsa_curve = "P256"
}

resource "tls_self_signed_cert" "argocd" {
  private_key_pem       = tls_private_key.argocd.private_key_pem
  dns_names             = [local.argocd_host]
  validity_period_hours = 8760
  allowed_uses          = ["digital_signature", "key_encipherment", "server_auth"]
  subject { common_name = local.argocd_host }
}

resource "kubectl_manifest" "argocd_tls" {
  sensitive_fields = ["data"]
  yaml_body = yamlencode({
    apiVersion = "v1"
    kind       = "Secret"
    type       = "kubernetes.io/tls"
    metadata   = { name = "argocd-tls", namespace = local.gw_ns }
    data = {
      "tls.crt" = base64encode(tls_self_signed_cert.argocd.cert_pem)
      "tls.key" = base64encode(tls_private_key.argocd.private_key_pem)
    }
  })
  depends_on = [helm_release.envoy_gateway]
}

# --- Envoy Service as NodePort on the kind-mapped ports ---
resource "kubectl_manifest" "envoyproxy" {
  yaml_body = <<-YAML
    apiVersion: gateway.envoyproxy.io/v1alpha1
    kind: EnvoyProxy
    metadata:
      name: kind-nodeport
      namespace: ${local.gw_ns}
    spec:
      provider:
        type: Kubernetes
        kubernetes:
          envoyService:
            type: NodePort
            patch:
              type: StrategicMerge
              value:
                spec:
                  ports:
                    - port: 80
                      nodePort: 30080
                    - port: 443
                      nodePort: 30443
  YAML
  depends_on = [helm_release.envoy_gateway]
}

resource "kubectl_manifest" "gatewayclass" {
  yaml_body = <<-YAML
    apiVersion: gateway.networking.k8s.io/v1
    kind: GatewayClass
    metadata:
      name: eg
    spec:
      controllerName: gateway.envoyproxy.io/gatewayclass-controller
      parametersRef:
        group: gateway.envoyproxy.io
        kind: EnvoyProxy
        name: kind-nodeport
        namespace: ${local.gw_ns}
  YAML
  depends_on = [kubectl_manifest.envoyproxy]
}

resource "kubectl_manifest" "gateway" {
  yaml_body = <<-YAML
    apiVersion: gateway.networking.k8s.io/v1
    kind: Gateway
    metadata:
      name: main
      namespace: ${local.gw_ns}
    spec:
      gatewayClassName: eg
      listeners:
        - name: http
          protocol: HTTP
          port: 80
          allowedRoutes: { namespaces: { from: All } }
        - name: https
          protocol: HTTPS
          port: 443
          tls:
            mode: Terminate
            certificateRefs:
              - name: argocd-tls
          allowedRoutes: { namespaces: { from: All } }
  YAML
  depends_on = [kubectl_manifest.gatewayclass, kubectl_manifest.argocd_tls]
}

resource "kubectl_manifest" "argocd_redirect" {
  yaml_body = <<-YAML
    apiVersion: gateway.networking.k8s.io/v1
    kind: HTTPRoute
    metadata:
      name: argocd-redirect
      namespace: argocd
    spec:
      parentRefs:
        - name: main
          namespace: ${local.gw_ns}
          sectionName: http
      hostnames: ["${local.argocd_host}"]
      rules:
        - filters:
            - type: RequestRedirect
              requestRedirect: { scheme: https, statusCode: 301 }
  YAML
  depends_on = [kubectl_manifest.gateway, helm_release.argocd]
}

resource "kubectl_manifest" "argocd_route" {
  yaml_body = <<-YAML
    apiVersion: gateway.networking.k8s.io/v1
    kind: HTTPRoute
    metadata:
      name: argocd
      namespace: argocd
    spec:
      parentRefs:
        - name: main
          namespace: ${local.gw_ns}
          sectionName: https
      hostnames: ["${local.argocd_host}"]
      rules:
        - backendRefs:
            - name: argocd-server
              port: 80
  YAML
  depends_on = [kubectl_manifest.gateway, helm_release.argocd]
}
