# CSS4003 — Final Project Report

| | |
|---|---|
| Student | Zangar Boranbai, s23067958 |
| Repository | https://github.com/yxngstxr/dv-zangar-boranbai-5834-campus-platform |
| Final commit / tag | tag `final` = release `v1.0.0` (https://github.com/yxngstxr/dv-zangar-boranbai-5834-campus-platform/releases/tag/v1.0.0) |
| Track | AWS Learner Lab (us-east-1) |
| Demo video | https://www.youtube.com/watch?v=JoWAZMZ2Abc |
| Live URL | none: the platform was destroyed after the final checks (section 15). The video and the screenshots show it running (address 44.214.56.223 before the rebuild in section 13). |

Evidence is a screenshot (`docs/screenshots`), command output (`docs/evidence`) or a link to a file,
PR or pipeline run. Paths are relative to the repository.

## 0. My variant

| Field | My value | Where it is applied (file / screenshot) |
|---|---|---|
| theme | Library books | `author` field in `app/db.py`, `APP_NAME` in `k8s/app/configmap.yaml`, README title; Fig. 33 |
| resource_prefix | dv-zangar-boranbai-5834 | all names: `infra/variables.tf`; Fig. 22, 17, 36 |
| vpc_cidr | 10.66.0.0/16 | `infra/network.tf`; Fig. 13, 16 |
| db_engine | postgresql, self-hosted on a VM | `infra/userdata/db.sh.tftpl`; Fig. 23 |
| clickhouse_required | yes | ClickHouse on the DB VM; Fig. 55 (events panel) |
| cluster | k3s-2-nodes | `infra/compute.tf`; Fig. 20 |
| logging_stack | cloudlogging-fluentbit | `k8s/logging/`; Fig. 63, 64 |
| password_min_length | 13 | `credcheck` in PostgreSQL, `app/security.py`, CI job; Fig. 23 |
| password_require_symbol | yes | same; `docs/evidence/check-password.txt` |
| hpa_cpu_target | 70 | `k8s/app/hpa.yaml`; Fig. 38 |
| alert_error_rate_pct | 1 | `k8s/monitoring/alerts.yml` (`HighErrorRate`); Fig. 56 |
| alert_p95_ms | 800 | `k8s/monitoring/alerts.yml` (`HighLatencyP95`); Fig. 56 |
| backup_cron_utc | `6 4 * * *` | systemd timer `OnCalendar=*-*-* 04:06:00 UTC`; Fig. 25 |
| backup_retention_days | 30 | S3 lifecycle rule `expire-backups`; Fig. 18 |

## 1. Architecture

```mermaid
flowchart LR
  user([Users]) -->|"HTTP :80 only"| server
  subgraph vpc["VPC 10.66.0.0/16"]
    subgraph pub["public 10.66.0.0/24"]
      server["k3s server<br/>Traefik, NAT, runner"]
    end
    subgraph priv["private 10.66.10.0/24"]
      agent["k3s agent<br/>app pods, Prometheus, Grafana"]
      db["DB VM<br/>PostgreSQL, ClickHouse"]
    end
  end
  server <--> agent
  agent -->|5432| db
  gh["GitHub Actions"] --> server
  server --> ecr[("ECR")]
  sm[("Secrets Manager")] --> agent
  db --> s3[("S3 backups")]
  agent --> cw[("CloudWatch Logs")]
```

Only port 80 of the server's Elastic IP is public. The agent and the database sit in the private
subnet without public addresses; the server also acts as NAT for them (no NAT Gateway, ADR 0007).
Nodes use the lab instance role, administration is through SSM (no SSH). The same diagram is in
`README.md`.

## 2. Linux operations

- Scripts with `set -euo pipefail`, usage messages and exit codes:
  [`ops/backup.sh`](../ops/backup.sh), [`ops/restore.sh`](../ops/restore.sh), [`ops/healthcheck.sh`](../ops/healthcheck.sh).
- Schedule: `platform-backup.timer` on the DB VM, `OnCalendar=*-*-* 04:06:00 UTC`, next run
  and units shown in Fig. 25. Backups appear in S3 (Fig. 27).
- VM bootstrap is automated with user data: [`infra/userdata/`](../infra/userdata) (k3s server and agent, database VM with PostgreSQL, `credcheck`, ClickHouse, exporters, timer).
- Troubleshooting commands are in the README ("Troubleshooting").

![Fig. 25: healthcheck and the backup timer](screenshots/25-db-healthcheck-timer.jpg)

## 3. Git workflow

- Branch protection on `main`: pull request required, six status checks required (`test`,
  `password-policy`, `secret-scan`, `dependency-audit`, `iac-scan`, `image-scan`), no bypass, no force push (Fig. 3, 8).
- 13 merged PRs over three days (#2, 4, 6, 8, 10, 12, 15, 16, 18, 19, 22, 23, 25), each from an issue and a branch: https://github.com/yxngstxr/dv-zangar-boranbai-5834-campus-platform/pulls?q=is%3Apr+is%3Amerged. Conventional commits (`feat:`, `fix:`, `ci:`, `docs:`, `build:`).
- Releases: v0.1.0, v0.2.0, v0.3.0, v1.0.0 with [`CHANGELOG.md`](../CHANGELOG.md): https://github.com/yxngstxr/dv-zangar-boranbai-5834-campus-platform/releases (Fig. 9).
- gitleaks on the whole history: no leaks (`docs/evidence/gitleaks-history.txt`).

![Fig. 3: branch protection](screenshots/03-git-branch-protection.jpg)
![Fig. 8: required status checks](screenshots/08-git-required-checks.jpg)

## 4. Cloud & network

- VPC `10.66.0.0/16`, public `10.66.0.0/24` and private `10.66.10.0/24` subnets (Fig. 13, 16; `docs/evidence/terraform-output.txt`).
- Firewall rules (`docs/evidence/security-groups.json`, Fig. 17):

| Group | Rule | Source | Why |
|---|---|---|---|
| server | tcp 80 | 0.0.0.0/0 | the only public port (ingress) |
| server | 6443, 10250, 8472/udp, 9100 | agent group | k3s API, kubelet, overlay, metrics |
| server | 443 | 10.66.10.0/24 | the private nodes reach AWS APIs through the NAT |
| db | 5432, 9187 | node group | PostgreSQL and its exporter, only from the k3s nodes |
| db | 8123 | server group | ClickHouse for the app |
| agent | 10250, 8472/udp, 9100 | server group | k3s node traffic |

- The database is not public: it has no public IP and its security group accepts only the k3s
  nodes. A connection attempt from my laptop fails (Fig. 26).
- No keys on VMs: the nodes authenticate with `LabInstanceProfile`; no credentials file exists, only the
  role-session cache (`docs/evidence/cluster-state.txt`, "node identity"; Fig. 21).

![Fig. 16: VPC resource map](screenshots/16-net-resource-map.jpg)
![Fig. 26: connection to the database from the laptop fails](screenshots/26-db-unreachable.jpg)
![Fig. 21: identity on a node is the role](screenshots/21-node-identity.jpg)

## 5. Docker & registry

- [`Dockerfile`](../Dockerfile): multi-stage, non-root; final image 116 MB compressed in ECR, runs as
  `uid=10001(app)` (`docs/evidence/cluster-state.txt`, "app user").
- ECR repository `dv-zangar-boranbai-5834/app` (immutable tags): each image has the 12-character git SHA tag and
  releases also have a semver tag, e.g. `e984dd7f5204` and `0.2.0` on the same image (`docs/evidence/ecr-images.txt`, Fig. 36). `latest` is never used.
- `compose.yaml` works for local development (Fig. 5, 6).

![Fig. 36: ECR images and tags](screenshots/36-ecr-images.jpg)

## 6. Orchestration (cluster)

- k3s with one server and one agent on EC2 (Fig. 20): `kubectl get nodes -o wide` in `docs/evidence/cluster-state.txt`.
- Manifests: [`k8s/`](../k8s) (Kustomize). `kubectl get deploy,svc,ingress,hpa,pvc -A` in Fig. 28 and in `docs/evidence/cluster-state.txt`.
- Deployment `library`: 2 replicas, requests 100m / 128Mi, limits 500m / 256Mi, liveness `/healthz`,
  readiness `/readyz`, restricted security context, PodDisruptionBudget, topology spread. The database is on its own VM in the private subnet.
- HPA 2–6 replicas at 70 % CPU: load of 60 clients pushed CPU to 168 %, replicas went 2 → 6, 28,985 requests all `200` (Fig. 38–42).
- Node failure drill: `kubectl drain` of the agent under load, pods moved to the server, 33,189 responses all `200` (Fig. 29; `ops/node-drill.sh`).
- Rolling update `0.2.0-rc2` with zero failed requests (33,519 × `200`) and rollback with
  `kubectl rollout undo` (Fig. 30–32; `ops/rollout-drill.sh`). Version after rollback: Fig. 34.

![Fig. 28: resources](screenshots/28-k8s-resources.jpg)
![Fig. 38: HPA before the load](screenshots/38-hpa-1.jpg)
![Fig. 41: HPA after the load, all responses 200](screenshots/41-hpa-load-result.jpg)
![Fig. 29: node drain drill](screenshots/29-k8s-node-drill.jpg)
![Fig. 30: rolling update](screenshots/30-k8s-rolling-update.jpg)
![Fig. 32: rollback and rollout history](screenshots/32-k8s-rollout-history.jpg)

## 7. Database: roles, policy, backups

- PostgreSQL 17 and ClickHouse 25.3, self-hosted on the private DB VM ([ADR 0002](adr/0002-database-on-its-own-vm.md)).
- Roles: [`db/roles.sql`](../db/roles.sql). `admin` owns the schema (DDL), `app_rw` has DML only (the app uses it),
  `app_ro` has SELECT only (Grafana uses it). Proof (Fig. 23, `ops/check-roles.sh`): `app_ro` INSERT → `permission denied for table items`; `app_rw` DROP TABLE → `must be owner of table items`.
- Password policy in the database (`credcheck`: minimum length 13, at least one special character, upper, lower, digit): a weak password is refused (Fig. 23: `password length should match ... (13)` and `... min_special characters (1)`).
- Policy in the application: `POST /api/admin/check-password` rejects `short1!` and `abcdefghijklmnop1` and accepts a strong one (`docs/evidence/check-password.txt`). The same check runs in the CI job `password-policy`.
- Backups to S3 daily at 04:06 UTC (Fig. 25, 27), expire after 30 days (Fig. 18).
- Restore test (Fig. 24, `ops/restore-drill.sh`): 2 rows → backup → `DROP TABLE` → restore from the latest backup → 2 rows again.
- ClickHouse: the app writes an event for every write; Grafana panel "Write events by action" reads them (Fig. 55).

![Fig. 23: least privilege and password policy](screenshots/23-db-roles-denied.jpg)
![Fig. 24: restore test](screenshots/24-db-restore.jpg)
![Fig. 27: backups in S3](screenshots/27-s3-backups.jpg)
![Fig. 18: 30-day lifecycle rule](screenshots/18-s3-lifecycle.jpg)

## 8. Secret management

- Secrets live in AWS Secrets Manager (`dv-zangar-boranbai-5834/db`, `/app`, `/k3s-token`), values hidden (Fig. 35). Terraform creates only empty placeholders; `ops/init-secrets.sh` generates values.
- They reach pods through External Secrets Operator (ADR 0003): ExternalSecret → Secret `library-secrets` →
  files in `/etc/library-secrets`, read through `*_FILE`.
- Rotation: `ops/rotate-db-password.sh` changed the `app_rw` password in Secrets Manager and PostgreSQL; the new value reached the pods
  (fingerprint changed `6fdc721c` → `fa028c72`) and `/readyz` returned 200 (Fig. 37).
- Nothing secret in git (gitleaks, section 3), in the image or in CI logs. Trivy and gitleaks run on every PR.

![Fig. 35: Secrets Manager (values hidden)](screenshots/35-secrets-list.jpg)
![Fig. 37: rotation](screenshots/37-secrets-rotation.jpg)

## 9. Security checks (CI gates)

| Gate | Tool | Workflow file | Blocking? |
|---|---|---|---|
| Secrets | gitleaks 8.21.2 | `.github/workflows/ci.yml` job `secret-scan` | yes (required check) |
| Image | Trivy 0.58.1, fails on HIGH/CRITICAL | `ci.yml` job `image-scan` | yes |
| Dependencies | pip-audit 2.7.3 | `ci.yml` job `dependency-audit` | yes |
| IaC | `trivy config` (Terraform and Kubernetes) | `ci.yml` job `iac-scan` | yes |
| Password policy | pytest with weak and strong examples | `ci.yml` job `password-policy` | yes |

- A blocked PR and its fix: PR #6 downgrades `python-multipart`; `dependency-audit` and `image-scan` fail and the merge is blocked
  (Fig. 10, 11); after the revert all checks pass (Fig. 12).
- Accepted exceptions are in [`.trivyignore`](../.trivyignore), each with a reason: AVD-AWS-0164 (the public subnet must assign public IPs), AVD-KSV-0109 (ConfigMap holds only file paths), AVD-KSV-0009 and AVD-KSV-0121 (node-exporter reports the host).

![Fig. 10: PR blocked by a gate](screenshots/10-ci-blocked-pr.jpg)
![Fig. 11: the failing check and its reason](screenshots/11-ci-blocked-log.jpg)
![Fig. 12: all checks green after the fix](screenshots/12-ci-fixed-pr.jpg)

## 10. Monitoring

- Prometheus scrapes the app (`/metrics`), both nodes (node-exporter), cAdvisor, kube-state-metrics, the database VM (node-exporter and postgres-exporter): all targets `up` (`ops/prom-targets.sh`; datasource test in Fig. 60).
- Grafana dashboard "Library books - service health", JSON in [`k8s/monitoring/library-books.json`](../k8s/monitoring/library-books.json): RED panels, pods and restarts, node CPU and memory, database health, PostgreSQL and ClickHouse tables (Fig. 53–58). Datasources: Fig. 59.
- Alert rules in [`k8s/monitoring/alerts.yml`](../k8s/monitoring/alerts.yml): `HighErrorRate` (5xx above 1 %), `HighLatencyP95` (above 800 ms), `DatabaseDown`, `PodRestarting`, `NodeDiskAlmostFull`, `TargetDown`.
- Fired on purpose with `ops/alert-drill.sh` (Dec 17, 20:45 UTC): PostgreSQL stopped under load, `DatabaseDown` firing after 1.5 minutes, `HighErrorRate` firing next, both resolved after PostgreSQL was started. Full output: `docs/evidence/alert-drill-2026-12-17.txt`. The restart that followed also fired `PodRestarting` (the pod exits when the database is unreachable at start).

![Fig. 53: dashboard, requests and pods](screenshots/53-grafana-dashboard-top.jpg)
![Fig. 56: last 24 hours, the drill is visible](screenshots/56-grafana-24h-top.jpg)
![Fig. 55: database health, books from PostgreSQL (app_ro) and events from ClickHouse](screenshots/55-grafana-dashboard-db.jpg)
![Fig. 59: datasources](screenshots/59-grafana-datasources.jpg)

## 11. Logging

- Stack: Fluent Bit DaemonSet → CloudWatch Logs, group `/dv-zangar-boranbai-5834/app` ([`k8s/logging/`](../k8s/logging), ADR 0006).
  Retention is 7 days (Fig. 63): enough for troubleshooting during the course and the cheapest useful setting.
- One request followed through the logs: a request sent with `X-Request-ID: demo-log-2` is found with
  Logs Insights (`filter request_id = 'demo-log-2'`, Fig. 64; also `ops/log-query.sh demo-log-2`).

![Fig. 63: log group and retention](screenshots/63-logs-retention.jpg)
![Fig. 64: query by request_id](screenshots/64-logs-request-id.jpg)

## 12. CI/CD

- Workflows: [`ci.yml`](../.github/workflows/ci.yml), [`deploy.yml`](../.github/workflows/deploy.yml), [`release.yml`](../.github/workflows/release.yml), [`rollback.yml`](../.github/workflows/rollback.yml).
- PR run: Fig. 12 (six checks). Deploy on `main` with the SHA tag: Fig. 45. Tag release behind the `prod` Environment with required approval: waiting (Fig. 46, 65) and approved (Fig. 47, 66); the version on the site changes (Fig. 48, 67).
- Rollback: Actions → `rollback` → image tag, or `bash ops/rollback.sh <tag>`. Proof: `/info` shows `aa05593bfcbc` after the rollback run (Fig. 50).
- Cloud auth from CI: a self-hosted runner on the k3s server uses the instance role (ADR 0004, Fig. 44). There are no cloud keys in GitHub secrets.

![Fig. 43: Environment prod with a required reviewer](screenshots/43-cd-environment-prod.jpg)
![Fig. 44: self-hosted runner](screenshots/44-cd-runner.jpg)
![Fig. 45: deploy on merge](screenshots/45-cd-deploy-run.jpg)
![Fig. 46: release waits for approval](screenshots/46-cd-release-waiting.jpg)
![Fig. 66: release v0.3.0 finished after approval](screenshots/66-cd-release-v030-success.jpg)
![Fig. 50: version after the rollback workflow](screenshots/50-cd-info-rollback.jpg)

## 13. Infrastructure as code

- Terraform layout: [`infra/`](../infra) — `network.tf`, `security.tf`, `compute.tf`, `storage.tf` (buckets with lifecycle, ECR), `secrets.tf` (placeholders), `logging.tf`, `variables.tf`, `outputs.tf`, `userdata/`, `modules/lab_bucket`. Variables and outputs are documented in `infra/README.md`.
- Clean plan after apply: `No changes. Your infrastructure matches the configuration.` (Fig. 14 and the final plan below).
- Destroy + apply from zero (Dec 18): `terraform destroy` removed all 57 resources in 4.5 minutes (13:53–13:58 UTC,
  `docs/evidence/terraform-destroy.txt`); a check afterwards found no instances, VPC, secrets, buckets, ECR repository or log groups, only the state bucket
  (`docs/evidence/after-destroy.txt`). `terraform apply` created the 57 resources again in 1.5 minutes
  (`docs/evidence/terraform-apply.txt`). The rest is scripted, as in the README: `ops/init-secrets.sh`, wait for the database VM, `ops/bootstrap-cluster.sh`,
  `ops/push-image.sh`, `ops/deploy.sh`, `ops/deploy-monitoring.sh`, `ops/deploy-logging.sh`. About 15 minutes after the apply started the app answered on the
  new address with `/readyz` = 200, two replicas, `ExternalSecret` = `SecretSynced`, 10 Prometheus targets up, Grafana datasources OK
  (`docs/evidence/ecr-images-after-reapply.txt`, `docs/evidence/logs-after-reapply.txt`), the roles proof passed again and
  `terraform plan` reported **No changes** (`docs/evidence/clean-plan-after-reapply.txt`). The only manual step is registering the GitHub runner with a new token (`ops/register-runner.sh`).
- State: remote, in the S3 bucket `dv-zangar-boranbai-5834-tfstate-758358555496` (versioned, outside git; `infra/backend.hcl` and `*.tfstate` are git-ignored).

![Fig. 13: terraform output](screenshots/13-tf-output.jpg)

## 14. Decisions (ADRs)

| # | Decision | Alternatives considered | Why |
|---|---|---|---|
| [0001](adr/0001-s3-buckets-in-learner-lab.md) | S3 buckets created by a CLI module | plain `aws_s3_bucket` | the lab policy denies a read that the provider needs |
| [0002](adr/0002-database-on-its-own-vm.md) | PostgreSQL and ClickHouse on a private VM | StatefulSet with PVC, managed RDS (forbidden) | simpler backups, isolation, the variant requires self-hosted |
| [0003](adr/0003-secrets-reach-pods-through-eso.md) | External Secrets Operator | a sync script in CI, hand-copied Secrets | no hand-copying, rotation reaches pods in a minute |
| [0004](adr/0004-cd-with-a-self-hosted-runner.md) | self-hosted runner with the instance role | OIDC role (cannot be created in the lab), pasted keys | no long-lived keys in GitHub |
| [0005](adr/0005-prometheus-and-grafana-in-the-cluster.md) | Prometheus and Grafana from plain manifests | kube-prometheus-stack, CloudWatch alarms | small and explainable; no Alertmanager (known gap) |
| [0006](adr/0006-logs-to-cloudwatch-with-fluent-bit.md) | Fluent Bit to CloudWatch Logs | Loki, the CloudWatch agent | variant `cloudlogging-fluentbit` |
| [0007](adr/0007-nat-on-the-server-instead-of-a-nat-gateway.md) | NAT on the k3s server | NAT Gateway (33 USD/month), public IPs | budget; the database stays private |

## 15. Cost and teardown

- Monthly estimate: about 104 USD if everything runs 24/7 (3 × t3.medium, 90 GB gp3, one public IPv4, secrets, logs); no NAT Gateway and no load balancer. Calculator: https://calculator.aws/#/estimate?id=5b4b6a665e45b404058dd10b4667cfc7a5d05c15 (Fig. 68, [`docs/cost.md`](cost.md)).
- Used: about 6 of 50 USD of the lab credit.
- What I destroyed and when: on Dec 18 at 13:53 UTC a first `terraform destroy` and `apply` proved reproducibility (section 13). At 14:38 UTC I ran the final `terraform destroy`: **57 resources destroyed** in 4.8 minutes (`docs/evidence/final-destroy.txt`). A check afterwards found no instances, VPC, Elastic IP, secrets, buckets, ECR repository or log groups; only the Terraform state bucket remains, because it is created outside Terraform and costs almost nothing (`docs/evidence/after-final-destroy.txt`). The defence uses this report, the slides and the demo video; the platform can be rebuilt with the steps in the README.

![Fig. 68: Pricing Calculator estimate](screenshots/68-cost-calculator.jpg)

## 16. Reflection

**What was hardest.** The Learner Lab limits shaped the design: no IAM roles (so a self-hosted runner and External Secrets with the instance role instead of OIDC), and a
policy that breaks the Terraform S3 resource (ADR 0001). Debugging the secrets mount (a read-only root filesystem broke `/run/secrets`) and a Windows-only encoding
problem in my SSM helper took the longest; I fixed both by reading the real error (`kubectl describe`, pod logs) and by returning command output as base64.
**What I would do next.** Add Alertmanager with e-mail, retry the database connection at app start (the alert drill showed pods exit when the database is down), HTTPS with cert-manager, and a second database node with replication.
