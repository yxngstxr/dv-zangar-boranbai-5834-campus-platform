#!/usr/bin/env bash
# Health of the database VM. Prints one line per check and exits 1 if any check fails.
set -euo pipefail

usage() {
  echo "usage: $0   (as root on the database VM)" >&2
  exit 2
}
[ $# -eq 0 ] && [ "$(id -u)" -eq 0 ] || usage

failed=0
check() {
  local name=$1
  shift
  if "$@" >/dev/null 2>&1; then
    echo "OK   $name"
  else
    echo "FAIL $name"
    failed=1
  fi
}

disk_below_85() { [ "$(df --output=pcent / | tail -1 | tr -dc 0-9)" -lt 85 ]; }
backup_recent() { [ $(($(date +%s) - $(cat /var/lib/platform/last-backup))) -lt 93600 ]; } # 26 h

check "postgresql accepts connections" pg_isready -q
check "clickhouse answers" clickhouse-client --query "SELECT 1"
check "backup timer active" systemctl is-active platform-backup.timer
check "last backup younger than 26h" backup_recent
check "root disk below 85%" disk_below_85
exit "$failed"
