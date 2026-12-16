output "vpc_id" {
  description = "VPC"
  value       = aws_vpc.main.id
}

output "vpc_cidr" {
  description = "VPC address range"
  value       = aws_vpc.main.cidr_block
}

output "subnets" {
  description = "Public and private subnet ranges"
  value = {
    public  = aws_subnet.public.cidr_block
    private = aws_subnet.private.cidr_block
  }
}

output "security_groups" {
  description = "Security group ids"
  value       = local.security_groups
}

output "ecr_repository_url" {
  description = "Where CI pushes images"
  value       = aws_ecr_repository.app.repository_url
}

output "backups_bucket" {
  description = "Database backups"
  value       = module.backups_bucket.name
}

output "files_bucket" {
  description = "Application attachments"
  value       = module.files_bucket.name
}

output "secret_names" {
  description = "Secrets Manager entries"
  value       = [aws_secretsmanager_secret.db.name, aws_secretsmanager_secret.app.name]
}
