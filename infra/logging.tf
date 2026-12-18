# Application logs: Fluent Bit on every node ships them here (see k8s/logging).
resource "aws_cloudwatch_log_group" "app" {
  name              = "/${var.prefix}/app"
  retention_in_days = var.log_retention_days
}
