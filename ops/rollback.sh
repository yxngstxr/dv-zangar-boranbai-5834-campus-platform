#!/usr/bin/env bash
# Roll the application back: to the previous revision, or to any image tag already in ECR.
set -euo pipefail

usage() {
  echo "usage: $0 [image-tag]    (without a tag: go back one revision)" >&2
  exit 2
}
[ $# -le 1 ] || usage
cd "$(dirname "$0")/.."

if [ $# -eq 1 ]; then
  bash ops/deploy.sh "$1"
else
  bash ops/ssm-run.sh server 'k3s kubectl -n library rollout undo deploy/library
k3s kubectl -n library rollout status deploy/library --timeout=240s'
fi
bash ops/ssm-run.sh server "k3s kubectl -n library get deploy library -o jsonpath='{.spec.template.spec.containers[0].image}{\"\\n\"}'"
