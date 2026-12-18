#!/usr/bin/env bash
# Generate every password once and store it in Secrets Manager. Existing values are
# kept. Nothing is printed, written to disk or passed through Terraform.
set -euo pipefail

usage() {
  echo "usage: $0" >&2
  exit 2
}
[ $# -eq 0 ] || usage
export AWS_DEFAULT_REGION=us-east-1
prefix=dv-zangar-boranbai-5834

# Meets the variant policy: 13+ characters, upper, lower, digit, symbol. URL-safe.
gen() { python -c 'import secrets; print("Lb-" + secrets.token_hex(12) + "_7Q")' | tr -d '\r'; }

# Add the keys that are missing, keep the ones that exist (so it can run again after an upgrade).
store() {
  local name=$1 json=$2 current merged
  current=$(aws secretsmanager get-secret-value --secret-id "$name" --query SecretString --output text 2>/dev/null | tr -d '\r' || true)
  [ "$current" = None ] && current=
  merged=$(CURRENT="$current" NEW="$json" "$(command -v python || command -v python3)" -c '
import json, os
new = json.loads(os.environ["NEW"])
old = json.loads(os.environ["CURRENT"] or "{}")
print(json.dumps({**new, **old}))')
  if [ "$merged" = "$current" ]; then
    echo "$name is complete, kept"
  else
    aws secretsmanager put-secret-value --secret-id "$name" --secret-string "$merged" >/dev/null
    echo "$name updated (missing keys added)"
  fi
}

store "$prefix/db" "{\"admin_password\":\"$(gen)\",\"app_rw_password\":\"$(gen)\",\"app_ro_password\":\"$(gen)\",\"clickhouse_password\":\"$(gen)\"}"
store "$prefix/app" "{\"secret_key\":\"$(python -c 'import secrets; print(secrets.token_urlsafe(48))' | tr -d '\r')\",\"grafana_admin_password\":\"$(gen)\"}"
