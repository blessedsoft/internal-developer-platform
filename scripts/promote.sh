#!/usr/bin/env bash
set -euo pipefail
service="${1:-}"
tag="${2:-}"
[[ "$service" && "$tag" ]] || { echo "Usage: $0 SERVICE IMAGE_TAG" >&2; exit 2; }
[[ "$tag" =~ ^[A-Za-z0-9._-]+$ ]] || { echo "IMAGE_TAG contains unsupported characters" >&2; exit 1; }
file="gitops/services/$service/kustomization.yaml"
[[ -f "$file" ]] || { echo "Unknown service: $service" >&2; exit 1; }
sed -i.bak -E "s/(newTag: ).*/\1$tag/" "$file"
rm -f "$file.bak"
echo "Updated $file. Review and merge this Git change to promote it."
