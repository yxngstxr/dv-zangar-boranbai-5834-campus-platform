#!/usr/bin/env bash
# Restore a backup from the bucket. Runs on the DB VM.
set -euo pipefail

usage() {
  echo "usage: $0 <postgres|clickhouse> [latest|<s3 key>]" >&2
  exit 2
}
[ $# -ge 1 ] && [ $# -le 2 ] && [ "$(id -u)" -eq 0 ] || usage
case "$1" in postgres | clickhouse) kind=$1 ;; *) usage ;; esac
key=${2:-latest}
# shellcheck source=/dev/null
. /etc/platform.env

if [ "$key" = latest ]; then
  key=$(aws s3api list-objects-v2 --bucket "$BACKUP_BUCKET" --prefix "$kind/" \
    --query 'sort_by(Contents, &LastModified)[-1].Key' --output text)
fi
[ -n "$key" ] && [ "$key" != None ] || { echo "no backup found" >&2; exit 1; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
aws s3 cp --only-show-errors "s3://$BACKUP_BUCKET/$key" "$work/backup"
chmod 755 "$work" && chmod 644 "$work/backup"

if [ "$kind" = postgres ]; then
  runuser -u postgres -- pg_restore --dbname=campus --clean --if-exists --single-transaction "$work/backup"
else
  clickhouse-client --query "TRUNCATE TABLE campus.events"
  gunzip -c "$work/backup" | clickhouse-client --query "INSERT INTO campus.events FORMAT Native"
fi
echo "restored $kind from s3://$BACKUP_BUCKET/$key"
