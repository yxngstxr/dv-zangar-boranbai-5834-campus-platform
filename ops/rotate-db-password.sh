#!/usr/bin/env bash
# Rotate the application's database password end to end:
# Secrets Manager -> PostgreSQL -> External Secrets -> pods. Nothing secret is printed.
set -euo pipefail

usage() {
  echo "usage: $0" >&2
  exit 2
}
[ $# -eq 0 ] || usage
cd "$(dirname "$0")/.."
export AWS_DEFAULT_REGION=us-east-1
secret_id=dv-zangar-boranbai-5834/db
url=$(bash ops/ssm-run.sh server 'curl -s -o /dev/null -w "%{http_code}" http://localhost/readyz' | head -1 | tr -d '\r\t ')

fingerprint() { bash ops/ssm-run.sh server 'k3s kubectl -n library get secret library-secrets -o jsonpath="{.data.DB_PASSWORD}" | sha256sum | cut -c1-8' | head -1 | tr -d '\r\t '; }

echo "readyz before: $url   secret fingerprint before: $(fingerprint)"
new=$(python -c 'import secrets; print("Lb-" + secrets.token_hex(12) + "_7Q")' | tr -d '\r')
current=$(aws secretsmanager get-secret-value --secret-id "$secret_id" --query SecretString --output text)
updated=$(NEW="$new" python -c 'import json,os,sys; d=json.loads(sys.stdin.read()); d["app_rw_password"]=os.environ["NEW"]; print(json.dumps(d))' <<<"$current")
aws secretsmanager put-secret-value --secret-id "$secret_id" --secret-string "$updated" >/dev/null
echo "1. new password stored in Secrets Manager"

bash ops/ssm-run.sh db '/opt/ops/apply-db-passwords.sh' | head -1
echo "2. new password set in PostgreSQL"

bash ops/ssm-run.sh server '
k3s kubectl -n library annotate externalsecret library-secrets force-sync=$(date +%s) --overwrite >/dev/null
sleep 10
k3s kubectl -n library rollout restart deploy/library >/dev/null
k3s kubectl -n library rollout status deploy/library --timeout=180s | tail -1'
echo "3. External Secrets delivered it, pods restarted"
echo "secret fingerprint after: $(fingerprint)"
bash ops/ssm-run.sh server 'curl -s -w " -> HTTP %{http_code}\n" http://localhost/readyz'
