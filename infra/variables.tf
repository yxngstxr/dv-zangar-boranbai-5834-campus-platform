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

variable "k3s_version" {
  description = "Pinned k3s release for server and agent."
  type        = string
  default     = "v1.37.3+k3s1"
}

variable "instance_types" {
  description = "VM sizes. ClickHouse and the monitoring stack need 4 GB."
  type        = map(string)
  default = {
    server = "t3.medium"
    agent  = "t3.medium"
    db     = "t3.medium"
  }
}

variable "instance_profile" {
  description = "The Learner Lab does not allow creating roles; it provides this profile."
  type        = string
  default     = "LabInstanceProfile"
}

variable "password_min_length" {
  description = "Variant password_min_length, enforced by the database."
  type        = number
  default     = 13
}

variable "log_retention_days" {
  description = "How long CloudWatch keeps the application logs"
  type        = number
  default     = 7
}
