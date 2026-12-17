#!/usr/bin/env bash
# Apply Kubernetes YAML (read from stdin) on the k3s server through SSM.
set -euo pipefail

usage() {
  echo "usage: $0 < manifest.yaml" >&2
  exit 2
}
[ $# -eq 0 ] && [ ! -t 0 ] || usage

payload=$(gzip -9 | base64 -w0)
"$(dirname "$0")/ssm-run.sh" server "echo $payload | base64 -d | gunzip | k3s kubectl apply -f -"
