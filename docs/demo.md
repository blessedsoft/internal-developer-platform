# Demonstration script

1. Generate `payments` with the golden-path script; show the generated manifest and its registration in both environment overlays.
2. Open a pull request, show Terraform validation, Checkov and Trivy gates, then merge and show the image published to GHCR.
3. Show Argo CD automatically syncing dev and production from the Git commit, then verify health and the `/health` endpoint.
4. Trigger or inspect an alert, use its runbook and Grafana/Loki to diagnose it, then revert the deployment commit and show Argo CD restoring the known-good image.
