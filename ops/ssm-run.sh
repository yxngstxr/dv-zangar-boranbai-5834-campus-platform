#!/usr/bin/env bash
# Run shell commands on a platform VM through SSM Run Command (no SSH, no keys).
# An argument "file:<path>" sends the content of a local script.
# The output travels as base64 so that no console encoding can break it (non-ASCII
# characters the console cannot show are printed as "?").
set -euo pipefail

usage() {
  echo "usage: $0 <server|agent|db> '<command>' ['<command>' ...]" >&2
  exit 2
}
[ $# -ge 2 ] || usage
case "$1" in server) name=k3s-server ;; agent) name=k3s-agent ;; db) name=db ;; *) usage ;; esac
shift

export MSYS_NO_PATHCONV=1 # Git Bash must not rewrite "/opt/..." in the commands into Windows paths
export AWS_DEFAULT_REGION=us-east-1
id=$(aws ec2 describe-instances --filters "Name=tag:Name,Values=dv-zangar-boranbai-5834-$name" \
  Name=instance-state-name,Values=running --query 'Reservations[].Instances[].InstanceId' --output text | tr -d '\r')
[ -n "$id" ] || { echo "no running VM named $name" >&2; exit 1; }

# The commands run in a script file; its output is returned base64-encoded.
py=$(command -v python || command -v python3)
params=$("$py" -c '
import base64, json, sys
script = "\n".join(open(a[5:], encoding="utf-8").read() if a.startswith("file:") else a for a in sys.argv[1:])
b64 = base64.b64encode(script.encode()).decode()
remote = f"echo {b64} | base64 -d >/tmp/ssm-job.sh; bash /tmp/ssm-job.sh >/tmp/ssm-job.out 2>&1; rc=$?; base64 -w0 /tmp/ssm-job.out; exit $rc"
print(json.dumps({"commands": [remote]}))' "$@")
cmd=$(aws ssm send-command --instance-ids "$id" --document-name AWS-RunShellScript \
  --parameters "$params" --query Command.CommandId --output text | tr -d '\r')

status=Pending
for _ in $(seq 1 120); do
  sleep 3
  status=$(aws ssm get-command-invocation --command-id "$cmd" --instance-id "$id" \
    --query Status --output text 2>/dev/null | tr -d '\r' || true)
  case "$status" in InProgress | Pending | Delayed | "") ;; *) break ;; esac
done
aws ssm get-command-invocation --command-id "$cmd" --instance-id "$id" \
  --query StandardOutputContent --output text | tr -d '\r\n' |
  env -u PYTHONUTF8 -u PYTHONIOENCODING "$py" -c '
import base64, sys
data = sys.stdin.read().strip()
data = data[: len(data) // 4 * 4]  # SSM cuts long output: keep whole base64 groups
if data:
    sys.stdout.reconfigure(errors="replace")
    sys.stdout.write(base64.b64decode(data).decode("utf-8", "replace"))'
[ "$status" = Success ]
