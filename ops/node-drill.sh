#!/usr/bin/env bash
# Node failure drill: drain the agent node under load; the pods must move to the server
# node and every request must still be answered. Runs on the k3s server:
#   ops/ssm-run.sh server 'file:ops/node-drill.sh'
set -uo pipefail
kc() { /usr/local/bin/k3s kubectl "$@"; }

server=$(kc get nodes -l node-role.kubernetes.io/control-plane -o jsonpath='{.items[0].metadata.name}')
agent=$(kc get nodes -l '!node-role.kubernetes.io/control-plane' -o jsonpath='{.items[0].metadata.name}')
echo "server node: $server   agent node: $agent"
echo "=== before"
kc -n library get pods -l app=library -o wide --no-headers | awk '{print $1, $3, $7}'

kc delete pod drill-load --ignore-not-found >/dev/null
# the load generator runs on the server node, which is not drained
kc run drill-load --restart=Never --image=williamyeh/hey \
  --overrides="{\"spec\":{\"nodeName\":\"$server\"}}" -- -z 120s -c 10 http://library.library.svc/api/items >/dev/null
sleep 15
echo "=== drain the agent node"
kc drain "$agent" --ignore-daemonsets --delete-emptydir-data --force --timeout=120s 2>&1 | tail -4
kc -n library wait --for=condition=Ready pod -l app=library --timeout=120s >/dev/null
echo "=== after the drain"
kc get nodes --no-headers
kc -n library get pods -l app=library -o wide --no-headers | awk '{print $1, $3, $7}'
sleep 100
echo "=== load result during the drill"
kc logs drill-load | grep -E "Requests/sec|Status code|\[[0-9]+\]\s+[0-9]+ responses|Error"
kc delete pod drill-load >/dev/null
kc uncordon "$agent"
kc get nodes --no-headers
