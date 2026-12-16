data "aws_caller_identity" "current" {}

locals {
  account = data.aws_caller_identity.current.account_id
  bucket_tags = {
    Project   = var.prefix
    ManagedBy = "terraform"
  }
}

module "backups_bucket" {
  source = "./modules/lab_bucket"
  name   = "${var.prefix}-backups-${local.account}"
  region = var.region
  tags   = local.bucket_tags
}

resource "aws_s3_bucket_lifecycle_configuration" "backups" {
  bucket = module.backups_bucket.name

  rule {
    id     = "expire-backups"
    status = "Enabled"

    filter {
      prefix = ""
    }

    expiration {
      days = var.backup_retention_days
    }

    noncurrent_version_expiration {
      noncurrent_days = var.backup_retention_days
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

module "files_bucket" {
  source = "./modules/lab_bucket"
  name   = "${var.prefix}-files-${local.account}"
  region = var.region
  tags   = local.bucket_tags
}

resource "aws_ecr_repository" "app" {
  name                 = "${var.prefix}/app"
  image_tag_mutability = "IMMUTABLE" # a tag always means the same image
  force_delete         = true        # so that terraform destroy removes everything

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name
  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the last 20 images"
      selection    = { tagStatus = "any", countType = "imageCountMoreThan", countNumber = 20 }
      action       = { type = "expire" }
    }]
  })
}
