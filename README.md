# platform-lab

Local platform lab: Terraform → kind → Argo CD (App of Apps) → GitOps workloads.

- `terraform/` — kind cluster, Argo CD (Helm), Envoy Gateway + Gateway API, root Application
- `gitops/apps/` — child Applications watched by the root app
- `gitops/platform/` — cluster add-ons and CRDs
