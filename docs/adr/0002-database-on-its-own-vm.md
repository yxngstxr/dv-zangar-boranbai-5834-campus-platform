# 0002. Run PostgreSQL and ClickHouse on their own private VM

## Status
Accepted

## Context
The variant requires a self-hosted PostgreSQL and ClickHouse on a two-node k3s cluster.
The node failure drill stops a cluster node and the application must keep answering.

## Decision
Both databases run as systemd services on a third VM in the private subnet, installed by
its user data. The `credcheck` extension enforces the password policy in PostgreSQL.
Backups go to S3 from a systemd timer on the same VM.

## Alternatives
- StatefulSet with a local-path volume: the data is tied to one node, so stopping that
  node takes the database down during the drill.
- Managed database (RDS): not allowed by the assignment.
- `passwordcheck` only: no setting for a required symbol.

## Consequences
One more VM to pay for and patch; the database VM is a single point of failure, covered
by backups (restore tested with `ops/restore-drill.sh`) and not by a replica.
