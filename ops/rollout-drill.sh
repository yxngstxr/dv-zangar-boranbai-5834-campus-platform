#!/usr/bin/env bash
# Rolling update under load with zero failed requests, then a rollback. Runs on the
# k3s server; the images are tagged $1 (current) and $2 (new):
#   ops/ssm-run.sh server 'file:ops/rollout-drill.sh'   (edit the two tags below)
set -uo pipefail
kc() { /usr/local/bin/k3s kubectl "$@"; }
repo=758358555496.dkr.ecr.us-east-1.amazonaws.com/dv-zangar-boranbai-5834/app
new=${1:-0.2.0-rc2}

server=$(kc get nodes -l node-role.kubernetes.io/control-plane -o jsonpath='{.items[0].metadata.name}')
kc delete pod roll-load --ignore-not-found >/dev/null
kc run roll-load --restart=Never --image=williamyeh/hey \
  --overrides="{\"spec\":{\"nodeName\":\"$server\"}}" -- -z 90s -c 10 http://library.library.svc/api/items >/dev/null
sleep 10
echo "=== rolling update to $new"
kc -n library set image deploy/library app=$repo:$new
kc -n library rollout status deploy/library --timeout=180s
echo "=== rollback"
kc -n library rollout undo deploy/library
kc -n library rollout status deploy/library --timeout=180s
sleep 45
echo "=== load result"
kc logs roll-load | grep -E "Requests/sec|Status code|\[[0-9]+\]\s+[0-9]+ responses|Error"
kc delete pod roll-load >/dev/null
echo "=== rollout history"
kc -n library rollout history deploy/library
kc -n library get deploy library -o jsonpath='{.spec.template.spec.containers[0].image}{"\n"}'
