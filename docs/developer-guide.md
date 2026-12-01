# Developer guide

Run `bash ./scripts/create-service.sh --name orders --image ghcr.io/acme/orders:1.0.0`, commit the generated directory and overlay registration, and open a pull request. CI must pass before merge, including a Trivy scan of the built image. Argo CD deploys both environment overlays from `main`; the generated service is scraped at `/metrics` and exposes `/health`. Run `bash ./scripts/promote.sh orders 1.0.0` for a reviewed image-tag change. Keep credentials out of Git: use the External Secrets manifest in `platform/secrets/` or cloud workload identity.
