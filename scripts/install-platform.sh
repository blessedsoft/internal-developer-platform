#!/usr/bin/env bash
set -euo pipefail
command -v helm >/dev/null || { echo "helm is required" >&2; exit 1; }
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo add fluent https://fluent.github.io/helm-charts
helm repo add external-secrets https://charts.external-secrets.io
helm repo update
external_secrets_role="$(terraform -chdir=terraform output -raw external_secrets_role_arn)"
loki_role="$(terraform -chdir=terraform output -raw loki_role_arn)"
helm upgrade --install external-secrets external-secrets/external-secrets --namespace external-secrets --create-namespace --values platform/secrets/external-secrets-values.yaml \
  --set-string "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn=$external_secrets_role"
helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack --namespace monitoring --create-namespace --values platform/monitoring/kube-prometheus-stack-values.yaml
loki_chunks="$(terraform -chdir=terraform output -raw loki_chunks_bucket)"
loki_ruler="$(terraform -chdir=terraform output -raw loki_ruler_bucket)"
loki_admin="$(terraform -chdir=terraform output -raw loki_admin_bucket)"
helm upgrade --install loki grafana/loki --namespace monitoring --values platform/logging/loki-values.yaml \
  --set-string "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn=$loki_role" \
  --set loki.storage.bucketNames.chunks="$loki_chunks" \
  --set loki.storage.bucketNames.ruler="$loki_ruler" \
  --set loki.storage.bucketNames.admin="$loki_admin"
helm upgrade --install fluent-bit fluent/fluent-bit --namespace monitoring --values platform/logging/fluent-bit-values.yaml
kubectl apply -f platform/rbac.yaml -f platform/monitoring/alerts.yaml -f platform/secrets/cluster-secret-store.yaml
echo "Platform components installed. Configure External Secrets before applying platform/secrets/."
