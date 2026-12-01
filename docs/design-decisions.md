# Design decisions

- A separate Terraform bootstrap creates the remote state bucket and lock table before the main stack is initialized.
- Terraform modules keep the AWS foundation short and repeatable.
- Argo CD is the only production deployer; Git is the audit trail.
- Kustomize avoids templating application manifests while keeping environment differences explicit.
- Default-deny network policy and non-root containers provide safe defaults without requiring an application framework.
- Cloud-managed EKS is used to reduce operational burden; dev uses one NAT gateway to limit cost.
