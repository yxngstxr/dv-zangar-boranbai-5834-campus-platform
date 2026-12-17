#!/usr/bin/env bash
# Deploy Prometheus, Grafana, kube-state-metrics and node-exporter (k8s/monitoring).
# Prometheus and Grafana read their configuration at start, so they are restarted.
set -euo pipefail

usage() {
  echo "usage: $0" >&2
  exit 2
}
[ $# -eq 0 ] || usage
cd "$(dirname "$0")/.."

kc=$(command -v kubectl || echo "k3s kubectl")
$kc kustomize k8s/monitoring | bash ops/k8s-apply.sh
bash ops/ssm-run.sh server '
k3s kubectl -n monitoring rollout restart deploy/prometheus deploy/grafana >/dev/null
for d in prometheus grafana kube-state-metrics; do k3s kubectl -n monitoring rollout status deploy/$d --timeout=240s; done
k3s kubectl -n monitoring get pods -o wide'
