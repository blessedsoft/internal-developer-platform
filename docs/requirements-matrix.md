# Requirements matrix

| Requirement | Implementation |
|---|---|
| Terraform, dev/prod, remote locking | `terraform/`, bootstrap S3 + DynamoDB, two tfvars |
| CI security gates | `.github/workflows/ci.yml` (Terraform validation, Trivy, Checkov) |
| GitOps and promotion | `gitops/argocd/application.yaml`, Kustomize overlays |
| Golden path | `scripts/create-service.sh` |
| Prometheus/Grafana/logging | `platform/monitoring/`, `platform/logging/`, `gitops/base/servicemonitor.yaml`, sample `/metrics`, `scripts/install-platform.sh` |
| Five alerts/runbooks | `platform/monitoring/alerts.yaml`, `docs/runbooks/` |
| RBAC/network policy/secrets | `platform/rbac.yaml`, `gitops/base/networkpolicy.yaml`, `platform/secrets/`; IAM is restricted to `platform/*` Secrets Manager keys |
| Five-layer architecture | `docs/architecture.md` (Mermaid diagram and layer mapping) |
| Four demonstration flows | `docs/demo.md`, `scripts/create-service.sh`, CI workflow, alert runbooks, Git revert procedure in `run.md` |
| Automated delivery | `.github/workflows/ci.yml` builds and publishes the image after validation; Argo CD auto-syncs dev and production from Git |
| Network segmentation and workload hardening | Private production EKS endpoint, private subnets, namespace quotas/limits, default-deny policy, non-root/read-only workloads |
| Portfolio deliverables | `docs/developer-guide.md`, `docs/operator-guide.md`, `docs/design-decisions.md`, `docs/cost-estimate.md`, `docs/demo.md` |
