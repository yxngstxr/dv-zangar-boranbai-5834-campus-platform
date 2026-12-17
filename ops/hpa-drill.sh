#!/usr/bin/env bash
# Show the HorizontalPodAutoscaler (target 70% CPU) scaling under load. Runs on the k3s server:
#   ops/ssm-run.sh server 'file:ops/hpa-drill.sh'
set -uo pipefail
k=/usr/local/bin/k3s
kc() { $k kubectl "$@"; }

echo "=== before"
kc -n library get hpa library
kc -n library get pods -l app=library -o wide

kc delete pod load --ignore-not-found >/dev/null
kc run load --restart=Never --image=williamyeh/hey -- -z 200s -c 60 http://library.library.svc/api/items >/dev/null
echo "=== load started: 60 concurrent clients for 200 s"
for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
  sleep 20
  echo "--- $((i * 20)) s"
  kc -n library get hpa library --no-headers
  kc -n library get pods -l app=library --no-headers | awk '{print $1, $3, $7}'
done
echo "=== load result"
kc logs load | grep -E "Requests/sec|Status code|\[[0-9]+\]|Average|99%"
kc delete pod load >/dev/null
echo "=== scale in is slow by design (stabilisation 120 s); current state:"
kc -n library get hpa library --no-headers
