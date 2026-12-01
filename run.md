# Running the Internal Developer Platform

This guide runs the platform from a clean AWS account through service deployment, production promotion, incident investigation and rollback.

The commands assume:

- AWS is the infrastructure provider.
- The repository is checked out locally.
- The current directory is the repository root.
- `bash` means Bash 4+, preferably on Linux, macOS or WSL.
- `terraform`, `kubectl`, `helm`, `docker` and `git` are installed.
- You have an AWS account and permission to create VPC, EKS, IAM, KMS, ECR, S3 and DynamoDB resources.

## 1. Configure local tools and AWS credentials

Verify the tools:

```bash
terraform version
kubectl version --client
helm version
docker version
aws --version
```

Configure AWS credentials using an approved method such as AWS SSO or environment credentials:

```bash
aws configure sso
aws sso login --profile YOUR_PROFILE
export AWS_PROFILE=YOUR_PROFILE
export AWS_REGION=eu-west-1
aws sts get-caller-identity
```

Do not commit credentials, kubeconfig files, `terraform.tfstate`, backend configuration containing sensitive values, or Kubernetes Secret manifests containing real passwords.

## 2. Bootstrap remote Terraform state

The bootstrap stack creates the encrypted/versioned S3 state bucket and DynamoDB lock table. It uses local state only for this one-time operation.

```bash
terraform -chdir=terraform/bootstrap init
terraform -chdir=terraform/bootstrap plan
terraform -chdir=terraform/bootstrap apply
```

Record the account ID and the names shown in the output or in the AWS console. The bootstrap stack protects the state bucket from accidental destruction.

## 3. Configure the Terraform backend

Copy the backend template:

```bash
cp terraform/backend.hcl.example terraform/backend.hcl
```

Edit `terraform/backend.hcl` and replace both placeholders. The values must match the bucket and DynamoDB table created by the bootstrap stack:

```hcl
bucket         = "YOUR_STATE_BUCKET"
key            = "internal-platform/terraform.tfstate"
region         = "eu-west-1"
dynamodb_table = "YOUR_LOCK_TABLE"
encrypt        = true
```

Initialize the main stack:

```bash
terraform -chdir=terraform init -backend-config=backend.hcl
```

The backend file is ignored by Git. Keep it local or store it in an approved secret/configuration system.

## 4. Provision the dev environment

Review `terraform/environments/dev.tfvars` before applying. Dev currently enables public EKS API access for demonstration. Restrict `cluster_endpoint_public_access_cidrs` to trusted IP ranges before using it outside a demo.

```bash
terraform -chdir=terraform plan \
  -var-file=environments/dev.tfvars \
  -out=dev.tfplan

terraform -chdir=terraform apply dev.tfplan
```

Configure `kubectl` for the new cluster:

```bash
aws eks update-kubeconfig \
  --region "$AWS_REGION" \
  --name "$(terraform -chdir=terraform output -raw cluster_name)"

kubectl get nodes
kubectl get ns
```

The production environment keeps the EKS API private. Access it from a VPN, bastion or CI runner that can reach the VPC.

## 5. Provision production

Production is a separate Terraform environment using the same implementation and remote state backend key. Use a separate state key if dev and production are deployed into the same AWS account.

For a shared account, use a production backend key such as:

```hcl
key = "internal-platform/production/terraform.tfstate"
```

Reinitialize the backend when switching environments:

```bash
terraform -chdir=terraform init \
  -reconfigure \
  -backend-config=backend.hcl

terraform -chdir=terraform plan \
  -var-file=environments/production.tfvars \
  -out=production.tfplan

terraform -chdir=terraform apply production.tfplan
```

Use separate AWS accounts for dev and production when possible. Do not apply a production plan until it has been reviewed.

## 6. Install Argo CD

Install Argo CD into the cluster:

```bash
kubectl create namespace argocd
kubectl apply -n argocd \
  -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

kubectl -n argocd rollout status deployment/argocd-server --timeout=10m
```

Update both files before applying them:

- `gitops/argocd/project.yaml`
- `gitops/argocd/application.yaml`

Replace `https://github.com/example/platform.git` with the HTTPS or SSH URL of this repository. The repository must be accessible to Argo CD. For a private repository, configure an Argo CD repository credential or deploy key; never commit that credential.

Apply the project and applications:

```bash
kubectl apply -f gitops/argocd/project.yaml
kubectl apply -f gitops/argocd/application.yaml
kubectl -n argocd get applications
```

The dev application has automated sync enabled. Production is intentionally manual so that promotion is a reviewed Git change.

## 7. Install monitoring, logging and secrets management

The installer adds Helm repositories, installs External Secrets, Prometheus/Grafana, Loki and Fluent Bit, then applies the platform RBAC, alert rules and SecretStore.

Run it from the repository root after Terraform has been applied:

```bash
bash ./scripts/install-platform.sh
```

The script reads these values from Terraform:

- `external_secrets_role_arn`
- `loki_role_arn`
- `loki_chunks_bucket`
- `loki_ruler_bucket`
- `loki_admin_bucket`

The AWS IAM roles use IRSA and are restricted to the required Secrets Manager or Loki S3 resources.

### Grafana credentials

Create the `grafana-admin` Secret from your approved secret manager before accessing Grafana. The expected keys are:

```text
admin-user
admin-password
```

For a short-lived local demonstration only, create it interactively and delete it afterward:

```bash
kubectl -n monitoring create secret generic grafana-admin \
  --from-literal=admin-user=admin \
  --from-literal=admin-password='USE_A_TEMPORARY_VALUE'
```

Do not commit this Secret or use a demonstration password in production.

### Verify platform components

```bash
kubectl get pods -n monitoring
kubectl get pods -n external-secrets
kubectl get prometheusrules -n monitoring
kubectl get clustersecretstore
```

## 8. Create a service with the golden path

The Bash generator creates a Kustomize service directory in less than five minutes:

```bash
bash ./scripts/create-service.sh \
  --name payments \
  --image ghcr.io/YOUR_ORG/payments:0.1.0
```

Review the generated files:

```bash
git diff -- gitops/services/payments
```

Commit and push the change:

```bash
git add gitops/services/payments
git commit -m "Add payments service"
git push origin YOUR_BRANCH
```

Open a pull request. CI must pass before merge. The workflow checks Terraform formatting and validation, Trivy filesystem vulnerabilities, the Docker image, Checkov Terraform security controls and Bash syntax.

## 9. Verify dev delivery

After the pull request is merged, Argo CD reconciles the dev application:

```bash
kubectl -n argocd get application sample-service-dev
kubectl -n platform-dev get deploy,pods,svc
kubectl -n platform-dev rollout status deployment/payments-sample-service
```

The generated service uses the base deployment with a name prefix. If your service has a different application label or port, update the generated Kustomize overlay and its container contract before merging.

Test the health endpoint through port-forwarding:

```bash
kubectl -n platform-dev port-forward svc/payments-sample-service 8080:80
curl http://127.0.0.1:8080/health
```

Expected response:

```text
ok
```

## 10. Promote to production

Promotion is a Git change and must be reviewed. Update the service image tag with the promotion helper:

```bash
bash ./scripts/promote.sh payments 0.1.0
git diff -- gitops/services/payments/kustomization.yaml
```

Open a pull request for the promotion. After approval and merge, sync production from Argo CD:

```bash
kubectl -n argocd get application sample-service-production
kubectl -n argocd describe application sample-service-production
kubectl -n platform-production rollout status deployment/payments-sample-service
```

Production is not configured for automated Argo CD sync. Use an explicit sync after the Git change has passed review:

```bash
argocd app sync sample-service-production
argocd app wait sample-service-production --health
```

If the Argo CD CLI is unavailable, use the Argo CD UI or apply the normal operational approval process.

## 11. Demonstrate observability and diagnosis

Check alerts:

```bash
kubectl -n monitoring get prometheusrules platform-alerts
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80
```

Open `http://127.0.0.1:3000`, sign in with the configured Grafana Secret, and inspect workload dashboards.

Inspect logs through Loki/Grafana or directly from Fluent Bit:

```bash
kubectl -n monitoring logs daemonset/fluent-bit --tail=100
kubectl -n platform-production logs deployment/payments-sample-service --tail=100
```

When an alert fires:

1. Read the alert name and its `runbook` annotation.
2. Check Argo CD sync and deployment history.
3. Inspect pod events and previous-container logs.
4. Check CPU, memory, node health and Loki logs.
5. Mitigate, document the incident and create a reviewed Git fix.

The five included alert runbooks are in `docs/runbooks/`.

## 12. Roll back with Git

Find the promotion commit:

```bash
git log --oneline -- gitops/services/payments
```

Revert it and push the revert:

```bash
git revert COMMIT_SHA
git push origin YOUR_BRANCH
```

After the revert is reviewed and merged, Argo CD returns the production manifest to the previous image tag:

```bash
argocd app sync sample-service-production
argocd app wait sample-service-production --health
kubectl -n platform-production rollout status deployment/payments-sample-service
```

Use `kubectl rollout undo` only for emergency mitigation; Git remains the source of truth and the Git revert must follow.

## 13. Useful verification commands

```bash
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform/bootstrap fmt -check -recursive
bash -n scripts/*.sh
kubectl get nodes
kubectl get applications -n argocd
kubectl get events -A --sort-by=.lastTimestamp
kubectl get networkpolicy -A
kubectl get role,rolebinding -A
```

Before a real production deployment, also run the repository CI workflow and validate the rendered manifests with the Kubernetes tooling used by your CI environment.

## 14. Cleanup

Destroy workloads before destroying the cluster. Production cleanup requires explicit approval because state buckets, Loki buckets and the Terraform lock table have deletion protection.

For a dev environment:

```bash
terraform -chdir=terraform plan \
  -var-file=environments/dev.tfvars \
  -destroy \
  -out=dev-destroy.tfplan

terraform -chdir=terraform apply dev-destroy.tfplan
```

The bootstrap state resources are deliberately protected. Remove them only after confirming that all Terraform states, audit requirements and recovery copies are no longer needed.