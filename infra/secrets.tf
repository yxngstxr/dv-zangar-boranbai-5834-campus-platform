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
