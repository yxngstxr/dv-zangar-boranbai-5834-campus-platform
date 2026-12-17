#!/usr/bin/env bash
# Print the 12-character git SHA tag of an image, given any of its tags (SHA or version).
set -euo pipefail

usage() {
  echo "usage: $0 <image-tag>" >&2
  exit 2
}
[ $# -eq 1 ] || usage
if [[ "$1" =~ ^[0-9a-f]{12}$ ]]; then
  echo "$1"
  exit 0
fi
sha=$(aws ecr describe-images --region us-east-1 --repository-name dv-zangar-boranbai-5834/app \
  --image-ids "imageTag=$1" --query 'imageDetails[0].imageTags[?length(@)==`12`]|[0]' --output text | tr -d '\r')
[ -n "$sha" ] && [ "$sha" != None ] || { echo "no git SHA tag found for image $1" >&2; exit 1; }
echo "$sha"
