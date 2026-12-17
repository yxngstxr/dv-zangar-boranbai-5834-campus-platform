#!/usr/bin/env bash
# Deploy an image tag to the cluster and wait until the rollout is finished.
set -euo pipefail

usage() {
  echo "usage: $0 <image-tag> [app-version]" >&2
  exit 2
}
[ $# -ge 1 ] && [ $# -le 2 ] || usage
tag=$1
version=${2:-$1}
cd "$(dirname "$0")/.."
sha=$(bash ops/resolve-sha.sh "$tag") # /info shows the git SHA even when we deploy by version

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -r k8s/app "$work/app"
sed -i "s/CHANGE_ME/$tag/g; s/GIT_SHA_PLACEHOLDER/$sha/; s/APP_VERSION_PLACEHOLDER/$version/" "$work"/app/*.yaml

# on the CI runner (the k3s server) only the k3s binary exists
kc=$(command -v kubectl || echo "k3s kubectl")
$kc kustomize "$work/app" | bash ops/k8s-apply.sh
bash ops/ssm-run.sh server 'k3s kubectl -n library rollout status deploy/library --timeout=240s'
