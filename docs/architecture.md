# Architecture

1. **Experience:** the service script creates a standard Kustomize service in seconds.
2. **Delivery:** GitHub Actions validates IaC, scans source/images and requires a pull request.
3. **Runtime:** Argo CD reconciles dev and production overlays into separate EKS environments.
4. **Platform:** Terraform creates VPC, EKS, ECR, remote state and locking.
5. **Operations:** Prometheus/Grafana scrape service metrics, Fluent Bit/Loki centralize logs, and alert runbooks support diagnosis.

Production promotion is a reviewed Git change from the dev overlay to the production overlay. Rollback is a revert of that change.

```mermaid
flowchart LR
  Dev[Developer] -->|service scaffold| Git[Git repository]
  Git --> CI[CI security gates]
  CI -->|merge| Config[GitOps manifests]
  Config --> Argo[Argo CD]
  Argo --> DevCluster[Private EKS dev]
  Argo --> ProdCluster[Private EKS production]
  DevCluster --> Metrics[Prometheus/Grafana]
  ProdCluster --> Metrics
  DevCluster --> Logs[Fluent Bit/Loki]
  ProdCluster --> Logs
```
