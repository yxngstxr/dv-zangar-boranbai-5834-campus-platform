# 0001. Create S3 buckets with the AWS CLI inside Terraform

## Status
Accepted

## Context
The Learner Lab service control policy denies `s3:GetBucketObjectLockConfiguration`.
The `aws_s3_bucket` resource calls it on every read, so it cannot be used.

## Decision
`modules/lab_bucket` creates and deletes only the bucket itself with a small script
called from `terraform_data`. Versioning, encryption, public access block, policy and
lifecycle stay normal Terraform resources.

## Alternatives
- `aws_s3_bucket`: fails with AccessDenied in the lab.
- `awscc_s3bucket`: reads the same forbidden setting through Cloud Control.
- Clicking buckets together in the console: breaks "everything is code".

## Consequences
`terraform plan` does not notice a bucket deleted by hand; Python and the AWS CLI are
needed wherever Terraform creates or destroys buckets.
