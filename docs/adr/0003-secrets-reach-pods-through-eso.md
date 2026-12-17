# 0003. Deliver secrets with External Secrets Operator

## Status
Accepted

## Context
Passwords and the application key must live in a cloud secret manager and reach the pods
without anybody copying them, and one password must be rotatable while the app keeps working.
The Learner Lab cannot create IAM roles or an OIDC provider.

## Decision
`ops/init-secrets.sh` generates the values once into AWS Secrets Manager. External Secrets
Operator runs in the cluster, reads them with the node's instance role (no cloud keys in the
cluster) and writes the Kubernetes Secret `library-secrets` every minute. The Secret is
mounted as files and the application reads `*_FILE` variables.

## Alternatives
- A CI job that creates the Secret with `kubectl create secret`: simpler, but the values
  pass through CI logs and the runner, and rotation needs a pipeline run.
- Secrets Store CSI driver: mounts without a Kubernetes Secret, but needs a provider
  DaemonSet and more setup for one application.
- Secrets in the ConfigMap or the image: forbidden by the assignment.

## Consequences
The application reads files once at start, so a rotation ends with a rolling restart
(`ops/rotate-db-password.sh`). Any pod on a node can reach the instance role through the
metadata service; a NetworkPolicy would narrow this and is left as future work.
