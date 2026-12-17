#!/usr/bin/env bash
# One-time cluster add-ons: External Secrets Operator (k8s/platform).
set -euo pipefail

usage() {
  echo "usage: $0" >&2
  exit 2
}
[ $# -eq 0 ] || usage
cd "$(dirname "$0")/.."

bash ops/k8s-apply.sh <k8s/platform/external-secrets.yaml
bash ops/ssm-run.sh server '
for i in $(seq 1 60); do
  k3s kubectl get crd externalsecrets.external-secrets.io >/dev/null 2>&1 &&
  k3s kubectl -n external-secrets rollout status deploy/external-secrets-webhook --timeout=5s >/dev/null 2>&1 && break
  sleep 5
done
k3s kubectl -n external-secrets get pods'
