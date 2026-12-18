# 0005. Monitor with Prometheus and Grafana inside the cluster

## Status
Accepted

## Context
The assignment asks for Prometheus scraping the application, the nodes and the database, a
Grafana dashboard exported as JSON and at least three alert rules, and the budget is small.

## Decision
Prometheus, kube-state-metrics, node-exporter and Grafana run in the `monitoring` namespace
from plain manifests. The database VM runs its own node-exporter and postgres-exporter.
Alert rules live in Prometheus: error rate above 1 %, p95 above 800 ms (the variant values),
database down, pod restarts, disk usage and unreachable targets. The dashboard is generated
by `deploy/grafana/make_dashboard.py` into `k8s/monitoring/library-books.json`. Grafana is the
only monitoring tool behind the public ingress (login required); Prometheus is not exposed.
Grafana reads PostgreSQL as the read-only role `app_ro` and ClickHouse as `analytics`.

## Alternatives
- kube-prometheus-stack (Helm): complete, but hundreds of objects that are hard to explain
  line by line, and heavy for two small nodes.
- CloudWatch metrics and alarms: cost money per metric and the assignment names Prometheus.
- Exposing Prometheus through the ingress: it has no login of its own.

## Consequences
No Alertmanager: a firing alert is visible in Prometheus and Grafana but nobody is notified.
Prometheus keeps three days of data on a local volume of one node; the history is lost if
that node is replaced. Adding Alertmanager with e-mail is the next step.
