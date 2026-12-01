# Internal Developer Platform

This repository is an internal developer platform which gives a team a repeatable path from service creation to production:

`create-service` → GitHub Actions security gates → image registry → GitOps → Argo CD → dev → production.

## Repository layout

- `terraform/` – AWS VPC, EKS, ECR, S3 state and DynamoDB state locking.
- `gitops/` – Argo CD application and Kustomize overlays for `dev` and `production`.
- `platform/` – RBAC, default-deny network policy, monitoring, logging and alerts.
- `scripts/create-service.sh` – golden-path service scaffold.
- `scripts/install-platform.sh` and `scripts/promote.sh` – platform installation and reviewed promotion.
- `.github/workflows/ci.yml` – tests, image build, Trivy and Checkov gates.
- `docs/` – architecture, developer, operator, decisions, cost and demo guides.

## Quick start

1. Configure AWS credentials and run `terraform -chdir=terraform/bootstrap init && terraform -chdir=terraform/bootstrap apply` to create the encrypted state bucket and lock table.
2. Copy `terraform/backend.hcl.example` to `terraform/backend.hcl`, fill in the bootstrap outputs, then run `terraform -chdir=terraform init -backend-config=backend.hcl` and `terraform -chdir=terraform apply -var-file=environments/dev.tfvars`.
3. Install Argo CD, replace the example Git repository URL in `gitops/argocd/`, run `bash ./scripts/install-platform.sh`, then apply the Argo CD manifests. Both environments reconcile approved Git changes automatically.
4. Create a service with `bash ./scripts/create-service.sh --name payments --image ghcr.io/example/payments:0.1.0`.

Before production use, configure GitHub OIDC trust, the secrets backend, alert receivers, image signing and backup retention for your organization.

## Requirements coverage

The checklist in `req.txt` is mapped to concrete files in `docs/requirements-matrix.md`.

For the complete installation, deployment, promotion, rollback and cleanup procedure, see [run.md](run.md).
