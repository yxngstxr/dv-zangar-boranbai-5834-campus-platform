#!/usr/bin/env bash
# After a deploy: the running version must be the one we asked for and the app must be ready.
set -euo pipefail

usage() {
  echo "usage: $0 <expected-git-sha> [base-url]" >&2
  exit 2
}
[ $# -ge 1 ] && [ $# -le 2 ] || usage
expected=$1
url=${2:-http://localhost}

for i in $(seq 1 20); do
  info=$(curl -fsS -m 5 "$url/info" 2>/dev/null || true)
  ready=$(curl -s -m 5 -o /dev/null -w '%{http_code}' "$url/readyz" || true)
  if [[ "$info" == *"\"git_sha\":\"$expected\""* && "$ready" == 200 ]]; then
    echo "smoke test passed: $expected is serving, /readyz = 200"
    exit 0
  fi
  echo "waiting ($i): readyz=$ready info=$info"
  sleep 6
done
echo "smoke test FAILED for $expected" >&2
exit 1
