# Infrastructure (Terraform, AWS Learner Lab)

| File | Creates |
|---|---|
| `network.tf` | VPC `10.66.0.0/16`, public and private subnet, routes, S3 endpoint |
| `security.tf` | security groups of the server, agent and database VMs |
| `storage.tf` | backup bucket (30-day expiry), attachment bucket, ECR repository |
| `secrets.tf` | empty Secrets Manager entries |
| `compute.tf`, `userdata/` | k3s server (public, also NAT), k3s agent and database VM (private) |
| `modules/lab_bucket` | an S3 bucket with the lab workaround (ADR 0001) |

```bash
bash infra/bootstrap-state.sh                          # once: state bucket + backend.hcl
terraform -chdir=infra init -backend-config=backend.hcl
terraform -chdir=infra apply
terraform -chdir=infra plan                            # must report no changes
terraform -chdir=infra destroy
```

The state bucket is created outside Terraform and survives `destroy`.

No SSH anywhere; run commands with `ops/ssm-run.sh <server|agent|db> '<command>'`.
