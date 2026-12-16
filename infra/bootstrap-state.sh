#!/usr/bin/env bash
# Creates the Terraform state bucket (once per account) and writes backend.hcl.
set -euo pipefail

cd "$(dirname "$0")"
prefix=dv-zangar-boranbai-5834
region=us-east-1
account=$(aws sts get-caller-identity --query Account --output text | tr -d '\r')
bucket="$prefix-tfstate-$account"

python modules/lab_bucket/bucket.py create "$bucket" "$region" "Project=$prefix"
aws s3api put-bucket-versioning --bucket "$bucket" --versioning-configuration Status=Enabled
aws s3api put-public-access-block --bucket "$bucket" --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

printf 'bucket       = "%s"\nkey          = "platform.tfstate"\nregion       = "%s"\nencrypt      = true\nuse_lockfile = true\n' \
  "$bucket" "$region" >backend.hcl
echo "wrote infra/backend.hcl"
