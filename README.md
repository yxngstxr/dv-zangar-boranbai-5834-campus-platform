# Library books — dv-zangar-boranbai-5834

CSS4003 DevOps 2 final project by Zangar Boranbai (s23067958): a library catalogue service
(FastAPI) and the platform that runs it in production on AWS (Learner Lab). Built from the
[course template](https://github.com/weeebdev-edu/css4003-final-project).

Demo video (3–5 min): https://www.youtube.com/watch?v=JoWAZMZ2Abc · Live URL: none, the platform was destroyed on 2026-12-18 after the final checks (rebuild with "Deploy from zero") · Report: `docs/report.pdf`

Each item is a book: `title`, `author`, `description`, and an optional attachment.

## My variant

| Field | Value | Where it is applied |
|---|---|---|
| theme | Library books | `APP_NAME`, `author` field, this title |
| resource_prefix | `dv-zangar-boranbai-5834` | every AWS and Kubernetes name (`infra/variables.tf`) |
| vpc_cidr | `10.66.0.0/16` | `infra/network.tf` |
| db_engine | postgresql (self-hosted VM) | ADR 0002, `infra/userdata/db.sh.tftpl` |
| clickhouse_required | yes | ClickHouse on the DB VM, Grafana panel |
| cluster | k3s-2-nodes | server + agent VM, `infra/compute.tf` |
| logging_stack | cloudlogging-fluentbit | `k8s/logging`, ADR 0006 |
| password_min_length | 13 | `credcheck` in PostgreSQL, `app/security.py`, CI job `password-policy` |
| password_require_symbol | yes | same |
| hpa_cpu_target | 70 % | `k8s/app/hpa.yaml` |
| alert_error_rate_pct | 1 | `k8s/monitoring/alerts.yml` |
| alert_p95_ms | 800 | `k8s/monitoring/alerts.yml` |
| backup_cron_utc | `6 4 * * *` | `platform-backup.timer` on the DB VM (`OnCalendar=*-*-* 04:06:00 UTC`) |
| backup_retention_days | 30 | S3 lifecycle rule, `infra/storage.tf` |

## Architecture

```mermaid
flowchart LR
  user([Users]) -->|"HTTP :80 (only public port)"| eip

  subgraph vpc["VPC 10.66.0.0/16 (us-east-1a)"]
    subgraph pub["public subnet 10.66.0.0/24"]
      server["k3s server t3.medium<br/>Traefik ingress, NAT for the private subnet<br/>GitHub runner, k3s control plane"]
    end
    subgraph priv["private subnet 10.66.10.0/24 (no public IP)"]
      agent["k3s agent t3.medium<br/>app pods x2-6 (HPA 70%)<br/>Prometheus, Grafana, Fluent Bit (all nodes)"]
      db["DB VM t3.medium<br/>PostgreSQL 17, ClickHouse<br/>backup timer 04:06 UTC, exporters"]
    end
  end
  eip["Elastic IP"] --> server
  server <-->|"k3s API 6443, VXLAN 8472"| agent
  agent -->|"5432 as app_rw"| db
  agent -->|"8123"| db

  ecr[("ECR<br/>SHA + semver tags")]
  sm[("Secrets Manager")]
  s3[("S3: backups (30 d), files")]
  cw[("CloudWatch Logs (7 d)")]
  gh["GitHub Actions<br/>CI, deploy, release, rollback"]

  gh -->|"self-hosted runner, instance role"| server
  server -->|pull| ecr
  sm -->|"External Secrets"| agent
  db -->|backup| s3
  agent --> s3
  agent -->|Fluent Bit| cw
  admin(["Admin"]) -.->|"SSM only, no SSH"| server
```

Public: only port 80 on the server's Elastic IP. Private: the agent and the database have no
public address; the database accepts connections only from the two k3s nodes (security group
references). Nodes use the lab instance role, there are no cloud keys on any VM or pod.
Administration is through SSM, `sshd` is disabled.

## Deploy from zero

Needs AWS CLI, Terraform, Docker and Git Bash; Learner Lab started and credentials in
`~/.aws/credentials`.

```bash
bash infra/bootstrap-state.sh                              # 1. state bucket, writes infra/backend.hcl
terraform -chdir=infra init -backend-config=backend.hcl
terraform -chdir=infra apply                               # 2. network, 3 VMs, ECR, buckets, secret placeholders
bash ops/init-secrets.sh                                   # 3. generate passwords into Secrets Manager
bash ops/ssm-run.sh db '/opt/ops/healthcheck.sh'           # 4. database ready? (see Troubleshooting)
bash ops/bootstrap-cluster.sh                              # 5. External Secrets Operator
bash ops/push-image.sh "$(git rev-parse --short=12 HEAD)"  # 6. build and push the image
bash ops/deploy.sh "$(git rev-parse --short=12 HEAD)" 1.0.0
bash ops/deploy-monitoring.sh && bash ops/deploy-logging.sh   # 7. Prometheus, Grafana, Fluent Bit
# 8. GitHub runner for CD: Settings -> Actions -> Runners -> New runner, then
bash ops/register-runner.sh <registration-token>
terraform -chdir=infra plan                                # must say: No changes
```

## Roll back

- Workflow: Actions -> **rollback** -> Run workflow -> `image_tag` (any tag in ECR).
- Terminal: `bash ops/rollback.sh` (previous revision) or `bash ops/rollback.sh <tag>`.
- Kubernetes only: `bash ops/ssm-run.sh server 'k3s kubectl -n library rollout undo deploy/library'`.

## Troubleshooting (app is down)

| Symptom | Command |
|---|---|
| Is anything answering? | `curl -i http://<server>/readyz` (503 = database or storage problem) |
| Pods | `bash ops/ssm-run.sh server 'k3s kubectl -n library get pods -o wide'` |
| Why a pod fails | `... 'k3s kubectl -n library describe pod <pod>'` and `... logs deploy/library` |
| Nodes | `... 'k3s kubectl get nodes'`; a stopped lab restarts VMs, give k3s 2 minutes |
| Database | `bash ops/ssm-run.sh db '/opt/ops/healthcheck.sh'`, `... db 'journalctl -u postgresql -n 50'` |
| Secrets not arriving | `... 'k3s kubectl -n library get externalsecret'` (status must be `SecretSynced`) |
| One request | `bash ops/log-query.sh <request_id>` (CloudWatch Logs Insights) |
| Alerts | `bash ops/ssm-run.sh server 'file:ops/prom-targets.sh'` |
| Lab credentials expired | Start Lab again, paste the new keys, re-run the command |

## Decisions (ADRs)

| # | Decision |
|---|---|
| [0001](docs/adr/0001-s3-buckets-in-learner-lab.md) | S3 buckets created by a CLI module (lab policy blocks a Terraform read) |
| [0002](docs/adr/0002-database-on-its-own-vm.md) | Self-hosted PostgreSQL and ClickHouse on a private VM |
| [0003](docs/adr/0003-secrets-reach-pods-through-eso.md) | Secrets reach pods through External Secrets Operator |
| [0004](docs/adr/0004-cd-with-a-self-hosted-runner.md) | CD with a self-hosted runner and the instance role |
| [0005](docs/adr/0005-prometheus-and-grafana-in-the-cluster.md) | Prometheus and Grafana in the cluster |
| [0006](docs/adr/0006-logs-to-cloudwatch-with-fluent-bit.md) | Fluent Bit to CloudWatch Logs |
| [0007](docs/adr/0007-nat-on-the-server-instead-of-a-nat-gateway.md) | NAT on the k3s server instead of a NAT Gateway |

## Cost

Estimate in the AWS Pricing Calculator (us-east-1, on demand): see `docs/cost.md`.
About 3.5 USD per day (104 USD per month) if left running, roughly 0 when destroyed. The final `terraform destroy`
output (57 resources) is in `docs/evidence/final-destroy.txt` and the report (section 15).

## The application

- Stores **items** (books) in PostgreSQL (MySQL is supported by the template), attachments in
  S3, and every write as an event in ClickHouse.
- Exposes **health checks**, **Prometheus metrics** and **JSON logs** with a `request_id`.
- Has a **password policy checker**: `POST /api/admin/check-password`.

### Run it locally

```bash
cp .env.example .env            # edit the values; never commit .env
docker compose up --build       # app + PostgreSQL
curl localhost:8000/readyz      # {"ready":true,...}
make venv && make test && make lint
```

## Configuration (environment variables)

Every setting is an environment variable. **Any secret can instead be read from
a file**: set `NAME_FILE=/path/to/file` (this is how Kubernetes and Docker
secrets are mounted).

| Variable | Required | Example / default | Meaning |
|---|---|---|---|
| `SECRET_KEY` | **yes** | 48 random chars | App secret. The app refuses to start if it's missing or shorter than 32 characters. |
| `DB_URL` | **yes** | `postgresql+psycopg://app_rw:${DB_PASSWORD}@db:5432/campus` | Database. Use `mysql+pymysql://...` for MySQL. |
| `DB_PASSWORD` | if `DB_URL` has `${DB_PASSWORD}` | from your secret manager | Filled into `DB_URL` and URL-encoded by the app. |
| `CLICKHOUSE_URL` | no | `clickhouse://analytics:PW@clickhouse:8123/campus` | Enables the ClickHouse events table. |
| `STORAGE_BACKEND` | no | `local` · `s3` · `gcs` | Where attachments go. |
| `BUCKET` | for s3/gcs | `ivanov-230103-files` | Bucket name (or a folder for `local`). |
| `APP_NAME` | no | `campus-app` | Shown on the home page. |
| `APP_OWNER` | no | `Ivanov Ivan (230103001)` | **Put your name and ID here.** Shown on `/` and `/info`. |
| `APP_VERSION`, `GIT_SHA` | no | set by your CI | Shown on `/info`; useful to prove which release is running. |
| `LOG_LEVEL`, `LOG_FORMAT` | no | `INFO`, `json` | Logging. Keep JSON in production. |
| `PASSWORD_MIN_LENGTH` | no | `12` | Used by the password checker. |

Cloud credentials are **not** configured here. boto3 (AWS) and
google-cloud-storage (GCP) use their default credential chains: an instance
role or service account in the cloud, `AWS_ENDPOINT_URL` for local emulators.
Never put access keys in the image, the repo or `.env` files you commit.

## Endpoints

| Method & path | What it does |
|---|---|
| `GET /` | HTML page with app name, owner, version and the host that served it |
| `GET /info` | JSON: version, git sha, hostname, db engine, storage backend |
| `GET /healthz` | Liveness: the process is up (no dependencies checked) |
| `GET /readyz` | Readiness: database and storage reachable, else **503** |
| `GET /metrics` | Prometheus: `http_requests_total`, `http_request_duration_seconds`, `items_total`, `db_up` |
| `GET/POST /api/items` | List (with `limit`, `offset`) / create items |
| `GET/PUT/DELETE /api/items/{id}` | Read / update / delete one item |
| `POST/GET /api/items/{id}/attachment` | Upload / download a file (multipart field `file`, max 10 MB) |
| `POST /api/admin/check-password` | `{"password": "..."}` → which policy rules pass |

Interactive API docs: `http://localhost:8000/docs`.

## Repository layout

```
app/            the service          tests/        pytest suite (SQLite)
db/             schema and roles     ops/          operations scripts (set -euo pipefail)
infra/          Terraform            k8s/          app, platform, monitoring, logging manifests
deploy/grafana  dashboard generator  docs/adr      decisions
.github/workflows  ci, deploy, release, rollback
```

## Database operations

PostgreSQL 17 and ClickHouse run on a private VM. Roles: `admin` (DDL), `app_rw` (DML,
used by the application), `app_ro` (SELECT only).

```bash
bash ops/init-secrets.sh                                  # once, before terraform apply
bash ops/ssm-run.sh db 'file:ops/check-roles.sh'        # least privilege + password policy
bash ops/ssm-run.sh db 'file:ops/restore-drill.sh'      # backup, drop, restore
bash ops/ssm-run.sh db '/opt/ops/healthcheck.sh'
bash ops/ssm-run.sh db '/opt/ops/restore.sh postgres latest'
```

Backups run daily at 04:06 UTC (`6 4 * * *`) and expire after 30 days.

## Kubernetes

Manifests are in `k8s/` (Kustomize). The cluster add-on External Secrets Operator is in `k8s/platform/`.

```bash
bash ops/bootstrap-cluster.sh                  # once: External Secrets Operator
bash ops/push-image.sh <git-sha>               # build and push to ECR
bash ops/deploy.sh <git-sha> <version>         # deploy and wait for the rollout
bash ops/ssm-run.sh server 'k3s kubectl -n library rollout undo deploy/library'   # roll back
bash ops/rotate-db-password.sh                 # rotate app_rw end to end
bash ops/ssm-run.sh server 'file:ops/hpa-drill.sh'        # autoscaling under load
bash ops/ssm-run.sh server 'file:ops/node-drill.sh'       # drain a node
bash ops/ssm-run.sh server 'file:ops/rollout-drill.sh'    # rolling update + rollback under load
```

## CI/CD

| Workflow | Starts on | Does |
|---|---|---|
| `ci` | pull request, push to `main` | lint, tests, password policy, gitleaks, pip-audit, Trivy, Terraform checks |
| `deploy` | push to `main` | build, push to ECR (SHA tag), deploy, smoke test, roll back on failure |
| `release` | tag `v*.*.*` | push SHA and version tags, then deploy to `prod` after approval |
| `rollback` | manual | deploy any image tag that exists in ECR |

Deploy jobs run on a runner on the k3s server that uses the instance role (ADR 0004).
Register it after every `terraform apply` with `bash ops/register-runner.sh <token>`.

Rollback: Actions -> rollback -> Run workflow -> image tag, or from a terminal
`bash ops/rollback.sh` (previous revision) / `bash ops/rollback.sh <tag>`.

## Logs

The application writes JSON lines (with a `request_id` that is also returned in the
`X-Request-Id` response header). Fluent Bit ships them to CloudWatch Logs, group
`/dv-zangar-boranbai-5834/app`, retention 7 days.

```bash
bash ops/deploy-logging.sh                 # Fluent Bit (the log group comes from Terraform)
curl -i -H 'X-Request-ID: demo-1' http://<server address>/api/items
bash ops/log-query.sh demo-1               # Logs Insights query by request_id
```

## Monitoring

Prometheus, Grafana, kube-state-metrics and node-exporter run in the `monitoring` namespace
(`k8s/monitoring/`); the database VM exports its own metrics.

```bash
bash ops/init-secrets.sh                   # also creates the Grafana admin password
bash ops/deploy-monitoring.sh              # deploy or update
bash ops/ssm-run.sh server 'file:ops/prom-targets.sh'   # targets and alert rules
bash ops/alert-drill.sh                    # stop PostgreSQL on purpose and watch the alerts
```

Grafana: `http://<server address>/grafana` (user `admin`, password in Secrets Manager under
`dv-zangar-boranbai-5834/app`, key `grafana_admin_password`). The dashboard "Library books -
service health" is exported in `k8s/monitoring/library-books.json`.

| Alert | Condition (variant values) |
|---|---|
| HighErrorRate | 5xx responses above 1 % for 2 minutes |
| HighLatencyP95 | p95 above 800 ms for 2 minutes |
| DatabaseDown | the app or the exporter cannot reach PostgreSQL for 1 minute |
| PodRestarting, NodeDiskAlmostFull, TargetDown | restarts, disk above 85 %, unreachable target |
