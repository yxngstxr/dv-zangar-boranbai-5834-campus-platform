#!/usr/bin/env bash
# Set the role passwords from Secrets Manager (first boot and rotation). Runs on the DB VM.
set -euo pipefail

usage() {
  echo "usage: $0   (as root on the database VM)" >&2
  exit 2
}
[ $# -eq 0 ] && [ "$(id -u)" -eq 0 ] || usage
# shellcheck source=/dev/null
. /etc/platform.env

secret=$(aws secretsmanager get-secret-value --region "$REGION" --secret-id "$DB_SECRET_ID" --query SecretString --output text)
ADMIN_PW=$(jq -r .admin_password <<<"$secret")
RW_PW=$(jq -r .app_rw_password <<<"$secret")
RO_PW=$(jq -r .app_ro_password <<<"$secret")
export ADMIN_PW RW_PW RO_PW

cd /opt/platform
runuser -u postgres -- psql -q -v ON_ERROR_STOP=1 -d campus -f roles.sql
echo "database role passwords applied"
