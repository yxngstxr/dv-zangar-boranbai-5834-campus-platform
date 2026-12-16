variable "region" {
  description = "AWS region. The Learner Lab allows us-east-1."
  type        = string
  default     = "us-east-1"
}

variable "prefix" {
  description = "Variant resource_prefix: the start of every resource name."
  type        = string
  default     = "dv-zangar-boranbai-5834"
}

variable "vpc_cidr" {
  description = "Variant vpc_cidr."
  type        = string
  default     = "10.66.0.0/16"
}

variable "availability_zone" {
  description = "Both subnets live in one zone: no cross-zone traffic cost."
  type        = string
  default     = "us-east-1a"
}

variable "backup_retention_days" {
  description = "Variant backup_retention_days: backups expire after this many days."
  type        = number
  default     = 30
}
