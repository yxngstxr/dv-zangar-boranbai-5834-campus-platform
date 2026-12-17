#!/usr/bin/env bash
# Trigger an alert on purpose: stop PostgreSQL for a few minutes while the app gets traffic,
# show the alerts firing in Prometheus, then start PostgreSQL again and show them resolve.
set -euo pipefail

usage() {
  echo "usage: $0" >&2
  exit 2
}
[ $# -eq 0 ] || usage
cd "$(dirname "$0")/.."

alerts='k3s kubectl -n monitoring exec deploy/prometheus -- wget -qO- http://localhost:9090/api/v1/alerts |
  python3 -c "
import json, sys
a = json.load(sys.stdin)[\"data\"][\"alerts\"]
print(\", \".join(\"%s=%s\" % (x[\"labels\"][\"alertname\"], x[\"state\"]) for x in a) or \"no active alerts\")"'

echo "=== traffic: 5 clients for 8 minutes"
bash ops/ssm-run.sh server '
k3s kubectl delete pod alert-load --ignore-not-found >/dev/null
k3s kubectl run alert-load --restart=Never --image=williamyeh/hey -- -z 480s -c 5 -q 5 http://library.library.svc/api/items >/dev/null
echo started'
sleep 45
echo "=== before: $(bash ops/ssm-run.sh server "$alerts")"

echo "=== $(date -u +%H:%M:%SZ) stopping PostgreSQL on the database VM"
bash ops/ssm-run.sh db 'systemctl stop postgresql; systemctl is-active postgresql || true'
for i in $(seq 1 12); do
  sleep 30
  state=$(bash ops/ssm-run.sh server "$alerts")
  echo "$(date -u +%H:%M:%SZ) $state"
  [[ "$state" == *"DatabaseDown=firing"* ]] && break
done

echo "=== $(date -u +%H:%M:%SZ) starting PostgreSQL again"
bash ops/ssm-run.sh db 'systemctl start postgresql; systemctl is-active postgresql'
for i in $(seq 1 12); do
  sleep 30
  state=$(bash ops/ssm-run.sh server "$alerts")
  echo "$(date -u +%H:%M:%SZ) $state"
  [[ "$state" == "no active alerts" ]] && break
done
bash ops/ssm-run.sh server 'k3s kubectl delete pod alert-load --ignore-not-found >/dev/null; curl -s -w " -> HTTP %{http_code}\n" http://localhost/readyz'
