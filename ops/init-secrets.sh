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

store() {
  local name=$1 value=$2
  if aws secretsmanager get-secret-value --secret-id "$name" >/dev/null 2>&1; then
    echo "$name already has a value, kept"
  else
    aws secretsmanager put-secret-value --secret-id "$name" --secret-string "$value" >/dev/null
    echo "$name initialised"
  fi
}

store "$prefix/db" "{\"admin_password\":\"$(gen)\",\"app_rw_password\":\"$(gen)\",\"app_ro_password\":\"$(gen)\",\"clickhouse_password\":\"$(gen)\"}"
store "$prefix/app" "{\"secret_key\":\"$(python -c 'import secrets; print(secrets.token_urlsafe(48))' | tr -d '\r')\"}"
