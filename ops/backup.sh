#!/usr/bin/env bash
# Dump PostgreSQL and the ClickHouse events to the backup bucket. Runs on the DB VM,
# started by platform-backup.timer on the variant schedule (6 4 * * * UTC).
set -euo pipefail

usage() {
  echo "usage: $0   (as root on the database VM)" >&2
  exit 2
}
[ $# -eq 0 ] && [ "$(id -u)" -eq 0 ] || usage
# shellcheck source=/dev/null
. /etc/platform.env

stamp=$(date -u +%Y%m%dT%H%M%SZ)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

runuser -u postgres -- pg_dump --format=custom campus >"$work/campus.dump"
pg_restore --list "$work/campus.dump" >/dev/null # refuse to upload a broken dump
aws s3 cp --only-show-errors "$work/campus.dump" "s3://$BACKUP_BUCKET/postgres/campus-$stamp.dump"

clickhouse-client --query "SELECT * FROM campus.events FORMAT Native" | gzip >"$work/events.native.gz"
aws s3 cp --only-show-errors "$work/events.native.gz" "s3://$BACKUP_BUCKET/clickhouse/events-$stamp.native.gz"

date -u +%s >/var/lib/platform/last-backup
echo "backup $stamp uploaded to s3://$BACKUP_BUCKET"
