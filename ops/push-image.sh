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
repo="$account.dkr.ecr.$AWS_DEFAULT_REGION.amazonaws.com/dv-zangar-boranbai-5834/app"

# Tags are immutable: a tag that already exists is kept (re-running a pipeline is safe).
exists() { aws ecr describe-images --repository-name dv-zangar-boranbai-5834/app --image-ids "imageTag=$1" >/dev/null 2>&1; }
if exists "$tag"; then
  echo "image tag $tag already in ECR"
  exit 0
fi

aws ecr get-login-password | docker login --username AWS --password-stdin "${repo%%/*}"
docker build -t "$repo:$tag" .
docker push "$repo:$tag"
if [ -n "${2:-}" ] && ! exists "$2"; then
  docker tag "$repo:$tag" "$repo:$2"
  docker push "$repo:$2"
fi
