# 0006. Ship logs to CloudWatch Logs with Fluent Bit

## Status
Accepted

## Context
The variant asks for cloud logging with Fluent Bit. The application already writes one JSON
object per line to stdout, with a `request_id`, and redacts secrets. Logs must outlive a pod
and be searchable by request.

## Decision
A Fluent Bit DaemonSet (`k8s/logging`) reads `/var/log/containers/*_library_app-*.log`,
parses the containerd line format and the JSON inside, and sends it to the CloudWatch log
group `/dv-zangar-boranbai-5834/app` using the node's instance role. Terraform creates the
group (`infra/logging.tf`) with seven days of retention (`log_retention_days`). Only the
application's logs are shipped, so no other namespace's output reaches the cloud.
`ops/log-query.sh <request_id>` runs a Logs Insights query.

## Alternatives
- Loki in the cluster: no cloud service, but another stateful component on small nodes.
- The CloudWatch agent or the AWS Fluent Bit image: same result, but the upstream image has
  the same output plugin and a documented YAML configuration.

## Consequences
Fluent Bit runs as root with every capability dropped and a read-only root filesystem,
because the files under `/var/log/pods` belong to root. The tail position is kept in an
`emptyDir`, so a restarted pod may skip or repeat a few lines. Seven days is enough for the
course; production would keep longer and archive to S3.
