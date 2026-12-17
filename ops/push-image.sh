#!/usr/bin/env bash
# Build the image and push it to ECR with the given tag (a git SHA or a semver tag).
set -euo pipefail

usage() {
  echo "usage: $0 <image-tag>" >&2
  exit 2
}
[ $# -eq 1 ] || usage
tag=$1
export AWS_DEFAULT_REGION=us-east-1
account=$(aws sts get-caller-identity --query Account --output text | tr -d '\r')
repo="$account.dkr.ecr.$AWS_DEFAULT_REGION.amazonaws.com/dv-zangar-boranbai-5834/app"

aws ecr get-login-password | docker login --username AWS --password-stdin "${repo%%/*}"
docker build -t "$repo:$tag" .
docker push "$repo:$tag"
