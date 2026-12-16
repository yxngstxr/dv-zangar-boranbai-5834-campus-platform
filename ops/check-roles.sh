#!/usr/bin/env bash
# Prove least privilege and the password policy. Run from the laptop:
#   ops/ssm-run.sh db 'file:ops/check-roles.sh'
# Exits 1 if anything that must be refused succeeds.
set -euo pipefail
. /etc/platform.env

secret=$(aws secretsmanager get-secret-value --region "$REGION" --secret-id "$DB_SECRET_ID" --query SecretString --output text)
host=$(hostname -I | awk '{print $1}')
failed=0

as_role() {
  role=$1
  PGPASSWORD=$(echo "$secret" | jq -r ".${role}_password") psql -h "$host" -U "$role" -d campus -v ON_ERROR_STOP=1 -c "$2" 2>&1
}
allowed() {
  echo "--- $1 (allowed): $2"
  as_role "$1" "$2" || failed=1
}
refused() {
  echo "--- $1 (must be refused): $2"
  if as_role "$1" "$2"; then
    echo "UNEXPECTED: it succeeded"
    failed=1
  fi
}

allowed app_rw "INSERT INTO items (title, author) VALUES ('role check', 'ops') RETURNING id"
allowed app_rw "DELETE FROM items WHERE title = 'role check'"
allowed app_ro "SELECT count(*) FROM items"
refused app_ro "INSERT INTO items (title) VALUES ('x')"
refused app_rw "DROP TABLE items"
refused app_rw "CREATE TABLE nope (id int)"

for weak in 'Short_1abcde' 'NoSymbolPassword123'; do
  echo "--- superuser (must be refused): CREATE ROLE with a weak password"
  if runuser -u postgres -- psql -v ON_ERROR_STOP=1 -c "CREATE ROLE policy_test PASSWORD '$weak'" 2>&1; then
    echo "UNEXPECTED: weak password accepted"
    runuser -u postgres -- psql -c "DROP ROLE policy_test"
    failed=1
  fi
done
exit "$failed"
