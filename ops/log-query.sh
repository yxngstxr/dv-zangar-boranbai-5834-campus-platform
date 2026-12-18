#!/usr/bin/env bash
# Find every log line of one request in CloudWatch Logs Insights.
#   ops/log-query.sh <request_id> [minutes, default 60]
set -euo pipefail

usage() {
  echo "usage: $0 <request_id> [minutes]" >&2
  exit 2
}
[ $# -ge 1 ] && [ $# -le 2 ] || usage
id=$1
minutes=${2:-60}
export AWS_DEFAULT_REGION=us-east-1
now=$(date +%s)
qid=$(aws logs start-query --log-group-name /dv-zangar-boranbai-5834/app \
  --start-time $((now - minutes * 60)) --end-time "$now" \
  --query-string "fields @timestamp, level, method, path, status, duration_ms, request_id | filter request_id = '$id' | sort @timestamp desc | limit 20" \
  --query queryId --output text | tr -d '\r')
for _ in $(seq 1 30); do
  state=$(aws logs get-query-results --query-id "$qid" --query status --output text | tr -d '\r')
  [ "$state" = Complete ] && break
  sleep 2
done
aws logs get-query-results --query-id "$qid" --output json |
  "$(command -v python || command -v python3)" -c '
import json, sys
for row in json.load(sys.stdin)["results"]:
    print(" ".join("%s=%s" % (f["field"], f["value"]) for f in row if f["field"] != "@ptr"))'
