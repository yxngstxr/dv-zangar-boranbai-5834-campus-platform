# Changelog

Versions follow [semantic versioning](https://semver.org/).

## [Unreleased]

## [1.0.0] - 2026-12-18

### Added
- Final report (`docs/report.pdf`) with evidence for every area, screenshots and command outputs in `docs/evidence`.
- ADR 0007: NAT on the k3s server instead of a NAT Gateway.
- Proof that the platform is reproducible: `terraform destroy` and `apply` from zero, then scripted deploy.

### Changed
- README: variant table, architecture diagram, deploy from zero, rollback, troubleshooting, demo video.

## [0.3.0] - 2026-12-18

### Added
- Logging: Fluent Bit DaemonSet sends the application logs to CloudWatch Logs (7 days), `ops/log-query.sh` finds a request by id.
- Monitoring: Prometheus, Grafana, kube-state-metrics, node-exporter, six alert rules and a dashboard exported as JSON.
- `ops/alert-drill.sh`: stops PostgreSQL on purpose and shows the alerts firing and resolving.

### Changed
- The k3s agent node is now `t3.medium` (the monitoring stack did not fit on `t3.small`).

## [0.2.0] - 2026-12-17

### Added
- Terraform: VPC `10.66.0.0/16`, firewall rules, ECR, S3 buckets, secret placeholders, three VMs.
- k3s cluster of two nodes; self-hosted PostgreSQL and ClickHouse with roles, password policy and daily backups.
- Kubernetes manifests: Deployment, Service, Ingress, HPA (70% CPU), External Secrets.
- Deploy on merge to `main`, release with approval, rollback by workflow or script.

## [0.1.0] - 2026-12-16

### Added
- Library books theme: `author` field, application name, README.
- Password policy of the variant: at least 13 characters, symbol required.
- CI gates: lint and tests, password policy, gitleaks, pip-audit, Trivy configuration and image scans.
