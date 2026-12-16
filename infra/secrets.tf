# Placeholders only. The values are written by a script outside Terraform, so no
# password ever reaches git or the Terraform state.

resource "aws_secretsmanager_secret" "db" {
  name                    = "${var.prefix}/db"
  description             = "Database passwords (superuser, admin, app_rw, app_ro, ClickHouse)"
  recovery_window_in_days = 0 # destroy + apply can reuse the name at once
}

resource "aws_secretsmanager_secret" "app" {
  name                    = "${var.prefix}/app"
  description             = "Application secrets (SECRET_KEY)"
  recovery_window_in_days = 0
}

# Written by the k3s server at first boot; the agent reads it to join.
resource "aws_secretsmanager_secret" "k3s_token" {
  name                    = "${var.prefix}/k3s-token"
  description             = "k3s cluster join token"
  recovery_window_in_days = 0
}
