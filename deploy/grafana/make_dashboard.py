# ruff: noqa: E501  (the PromQL and SQL queries are long single lines on purpose)
"""Builds k8s/monitoring/library-books.json (the Grafana dashboard exported into git).

python deploy/grafana/make_dashboard.py
"""

import json
import pathlib

PROM = {"type": "prometheus", "uid": "prometheus"}
PG = {"type": "postgres", "uid": "postgres"}
CH = {"type": "grafana-clickhouse-datasource", "uid": "clickhouse"}
panels = []
_id = 0
_y = 0


def row(title):
    global _id, _y
    _id += 1
    panels.append(
        {"id": _id, "type": "row", "title": title, "collapsed": False, "gridPos": {"h": 1, "w": 24, "x": 0, "y": _y}}
    )
    _y += 1


def panel(kind, title, targets, x, w, h=7, unit=None, ds=PROM, thresholds=None, **extra):
    global _id
    _id += 1
    defaults = {"unit": unit} if unit else {}
    if thresholds:
        defaults["thresholds"] = {"mode": "absolute", "steps": [{"color": c, "value": v} for c, v in thresholds]}
        defaults["color"] = {"mode": "thresholds"} if kind == "stat" else {"mode": "palette-classic"}
    panels.append(
        {
            "id": _id,
            "type": kind,
            "title": title,
            "datasource": ds,
            "gridPos": {"h": h, "w": w, "x": x, "y": _y},
            "fieldConfig": {"defaults": defaults, "overrides": []},
            "targets": [dict(t, datasource=ds, refId=chr(65 + i)) for i, t in enumerate(targets)],
            **extra,
        }
    )


def end_row(h=7):
    global _y
    _y += h


def q(expr, legend=None):
    return {"expr": expr, "legendFormat": legend or ""}


# --- RED: rate, errors, duration (alert thresholds of the variant: 1 % and 800 ms)
row("Requests: rate, errors, duration")
panel(
    "timeseries",
    "Request rate (req/s)",
    [
        q('sum(rate(http_requests_total{route!="/metrics"}[1m]))', "all"),
        q('sum by (status) (rate(http_requests_total{route!="/metrics"}[1m]))', "{{status}}"),
    ],
    0,
    8,
    unit="reqps",
)
panel(
    "timeseries",
    "Error rate (5xx, %) - alert above 1 %",
    [
        q(
            '100 * sum(rate(http_requests_total{status=~"5.."}[5m])) / sum(rate(http_requests_total{route!="/metrics"}[5m]))',
            "5xx %",
        )
    ],
    8,
    8,
    unit="percent",
    thresholds=[("green", None), ("red", 1)],
    options={"legend": {"showLegend": False}},
)
panel(
    "timeseries",
    "Latency p50 / p95 (ms) - alert above 800 ms",
    [
        q(
            '1000 * histogram_quantile(0.5, sum by (le) (rate(http_request_duration_seconds_bucket{route!="/metrics"}[5m])))',
            "p50",
        ),
        q(
            '1000 * histogram_quantile(0.95, sum by (le) (rate(http_request_duration_seconds_bucket{route!="/metrics"}[5m])))',
            "p95",
        ),
    ],
    16,
    8,
    unit="ms",
)
end_row()

# --- pods
row("Pods")
panel(
    "stat",
    "Running pods",
    [q('count(kube_pod_status_phase{namespace="library",phase="Running"} == 1)')],
    0,
    4,
    thresholds=[("red", None), ("green", 2)],
)
panel(
    "stat",
    "HPA replicas (target 70 % CPU)",
    [q('kube_horizontalpodautoscaler_status_current_replicas{namespace="library"}')],
    4,
    4,
)
panel(
    "stat",
    "Container restarts",
    [q('sum(kube_pod_container_status_restarts_total{namespace="library"})')],
    8,
    4,
    thresholds=[("green", None), ("orange", 1), ("red", 4)],
)
panel(
    "timeseries",
    "Pod CPU (cores)",
    [q('sum by (pod) (rate(container_cpu_usage_seconds_total{namespace="library",container="app"}[1m]))', "{{pod}}")],
    12,
    12,
    unit="short",
)
end_row()

# --- nodes
row("Nodes")
panel(
    "timeseries",
    "Node CPU used (%)",
    [q('100 - 100 * avg by (instance) (rate(node_cpu_seconds_total{mode="idle"}[2m]))', "{{instance}}")],
    0,
    8,
    unit="percent",
)
panel(
    "timeseries",
    "Node memory used (%)",
    [q("100 * (1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)", "{{instance}}")],
    8,
    8,
    unit="percent",
)
panel(
    "timeseries",
    "Root disk used (%)",
    [
        q(
            '100 * (1 - node_filesystem_avail_bytes{mountpoint="/",fstype!="tmpfs"} / node_filesystem_size_bytes{mountpoint="/",fstype!="tmpfs"})',
            "{{instance}}",
        )
    ],
    16,
    8,
    unit="percent",
)
end_row()

# --- database health
row("Database")
panel("stat", "PostgreSQL up (exporter)", [q("max(pg_up)")], 0, 4, thresholds=[("red", None), ("green", 1)])
panel("stat", "Database reachable from the app", [q("max(db_up)")], 4, 4, thresholds=[("red", None), ("green", 1)])
panel("stat", "Books in the catalogue", [q("max(items_total)")], 8, 4)
panel("timeseries", "PostgreSQL connections", [q('pg_stat_database_numbackends{datname="campus"}', "campus")], 12, 6)
panel(
    "stat",
    "Firing alerts",
    [q('count(ALERTS{alertstate="firing"}) or vector(0)')],
    18,
    6,
    thresholds=[("green", None), ("red", 1)],
)
end_row()

# --- reporting through the read-only role, and ClickHouse events
row("Reporting (read-only role) and analytics events")
panel(
    "table",
    "Books (PostgreSQL, role app_ro)",
    [
        {
            "rawSql": "SELECT id, title, author, created_at FROM items ORDER BY id DESC LIMIT 10",
            "format": "table",
            "editorMode": "code",
        }
    ],
    0,
    12,
    ds=PG,
)
panel(
    "table",
    "Write events by action (ClickHouse)",
    [
        {
            "rawSql": "SELECT action, count() AS events, max(ts) AS last_event FROM campus.events GROUP BY action ORDER BY events DESC",
            "format": 1,
            "editorMode": "code",
        }
    ],
    12,
    12,
    ds=CH,
)
end_row()

dashboard = {
    "uid": "library-books",
    "title": "Library books - service health",
    "tags": ["library", "red"],
    "timezone": "utc",
    "schemaVersion": 41,
    "version": 1,
    "refresh": "10s",
    "time": {"from": "now-30m", "to": "now"},
    "panels": panels,
}
out = pathlib.Path(__file__).resolve().parents[2] / "k8s" / "monitoring" / "library-books.json"
out.write_text(json.dumps(dashboard, indent=2) + "\n", encoding="utf-8")
print(f"wrote {out} with {len(panels)} panels")
