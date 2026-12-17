#!/usr/bin/env bash
# Build the image and push it to ECR with the given tag (a git SHA). An optional second
# argument is an additional tag (a semver version) for the same image.
set -euo pipefail

usage() {
  echo "usage: $0 <image-tag> [extra-tag]" >&2
  exit 2
}
[ $# -ge 1 ] && [ $# -le 2 ] || usage
tag=$1
export AWS_DEFAULT_REGION=us-east-1
account=$(aws sts get-caller-identity --query Account --output text | tr -d '\r')
registry="$account.dkr.ecr.$AWS_DEFAULT_REGION.amazonaws.com"
repo="$registry/dv-zangar-boranbai-5834/app"
name=dv-zangar-boranbai-5834/app

# Tags are immutable: a tag that already exists is kept (re-running a pipeline is safe).
exists() { aws ecr describe-images --repository-name "$name" --image-ids "imageTag=$1" >/dev/null 2>&1; }

if exists "$tag"; then
  echo "image tag $tag already in ECR"
else
  aws ecr get-login-password | docker login --username AWS --password-stdin "$registry"
  docker build -t "$repo:$tag" .
  docker push "$repo:$tag"
fi

# Add the version tag to the same image (copy the manifest, no rebuild).
if [ -n "${2:-}" ]; then
  if exists "$2"; then
    echo "image tag $2 already in ECR"
  else
    # The manifest must be copied byte for byte, or the new tag points at a different digest.
    file=.manifest.tmp # relative path: the Windows AWS CLI cannot read an MSYS /tmp path
    trap 'rm -f "$file"' EXIT
    aws ecr batch-get-image --repository-name "$name" --image-ids "imageTag=$tag" \
      --query 'images[0].imageManifest' --output json |
      "$(command -v python || command -v python3)" -c 'import json,sys; sys.stdout.buffer.write(json.load(sys.stdin).encode())' >"$file"
    aws ecr put-image --repository-name "$name" --image-tag "$2" --image-manifest "file://./$file" >/dev/null
    echo "tagged $tag as $2"
  fi
fi
