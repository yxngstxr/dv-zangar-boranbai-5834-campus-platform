#!/usr/bin/env bash
# List the Prometheus scrape targets and the alert rules with their state (runs on the k3s server):
#   ops/ssm-run.sh server 'file:ops/prom-targets.sh'
set -uo pipefail
kc() { /usr/local/bin/k3s kubectl "$@"; }
p() { kc -n monitoring exec deploy/prometheus -- wget -qO- "http://localhost:9090$1"; }

echo "=== targets"
p '/api/v1/targets?state=active' | python3 -c '
import json, sys
for t in sorted(json.load(sys.stdin)["data"]["activeTargets"], key=lambda t: (t["labels"]["job"], t["scrapeUrl"])):
    print("%-5s %-20s %s" % (t["health"], t["labels"]["job"], t["scrapeUrl"]))'
echo "=== alert rules"
p '/api/v1/rules' | python3 -c '
import json, sys
for g in json.load(sys.stdin)["data"]["groups"]:
    for r in g["rules"]:
        print("%-9s %-22s for=%ss" % (r["state"], r["name"], r["duration"]))'
