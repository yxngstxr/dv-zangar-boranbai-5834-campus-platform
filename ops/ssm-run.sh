#!/usr/bin/env bash
# Run shell commands on a platform VM through SSM Run Command (no SSH, no keys).
# An argument "file:<path>" sends the content of a local script.
set -euo pipefail

usage() {
  echo "usage: $0 <server|agent|db> '<command>' ['<command>' ...]" >&2
  exit 2
}
[ $# -ge 2 ] || usage
case "$1" in server) name=k3s-server ;; agent) name=k3s-agent ;; db) name=db ;; *) usage ;; esac
shift

# The AWS CLI needs AWS_CLI_OUTPUT_ENCODING to print non-ASCII output on a Windows console.
export MSYS_NO_PATHCONV=1 # Git Bash must not rewrite "/opt/..." in the commands into Windows paths
export AWS_DEFAULT_REGION=us-east-1 PYTHONIOENCODING=utf-8 PYTHONUTF8=1 AWS_CLI_OUTPUT_ENCODING=UTF-8
id=$(aws ec2 describe-instances --filters "Name=tag:Name,Values=dv-zangar-boranbai-5834-$name" \
  Name=instance-state-name,Values=running --query 'Reservations[].Instances[].InstanceId' --output text | tr -d '\r')
[ -n "$id" ] || { echo "no running VM named $name" >&2; exit 1; }

params=$(python -c 'import json,sys; print(json.dumps({"commands": [open(a[5:], encoding="utf-8").read() if a.startswith("file:") else a for a in sys.argv[1:]]}))' "$@")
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
  --query '[StandardOutputContent,StandardErrorContent]' --output text
[ "$status" = Success ]
