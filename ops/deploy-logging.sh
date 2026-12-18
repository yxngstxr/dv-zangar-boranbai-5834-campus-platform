#!/usr/bin/env bash
# Deploy Fluent Bit (k8s/logging). The log group itself comes from Terraform (infra/logging.tf).
set -euo pipefail

usage() {
  echo "usage: $0" >&2
  exit 2
}
[ $# -eq 0 ] || usage
cd "$(dirname "$0")/.."

kubectl kustomize k8s/logging | bash ops/k8s-apply.sh
bash ops/ssm-run.sh server '
k3s kubectl -n logging rollout restart ds/fluent-bit >/dev/null
k3s kubectl -n logging rollout status ds/fluent-bit --timeout=180s
k3s kubectl -n logging get pods -o wide'
