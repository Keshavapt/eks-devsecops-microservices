# 04 — Observability, SRE & Telemetry

> **SLI/SLO-Driven Reliability, the 4 Golden Signals, and Incident Triage**

---

## 🎯 The Problem This Solves

Traditional monitoring relies on raw infrastructure threshold alerts (e.g., `CPU > 85%` or `Disk > 90%`):
* **Alert Fatigue**: Hundreds of alerts fire at 3 AM for non-critical spikes that do not affect users.
* **No Business Impact Visibility**: A CPU at 95% is completely fine if users receive 200 OK responses in <50ms.
* **High MTTR (Mean Time to Resolution)**: On-call engineers scramble without clear triage steps or runbook links.

---

## 🏛️ Architectural Concepts & Solution Design

```
┌─────────────────────────────────────────────────────────────┐
│                    PROMETHEUS & GRAFANA                     │
│                                                             │
│   ┌─────────────────────────────────────────────────────┐   │
│   │ The 4 Golden Signals                                │   │
│   │ • Latency: HTTP request duration (p95 / p99)        │   │
│   │ • Traffic: Requests Per Second (RPS)                │   │
│   │ • Errors: HTTP 5xx error rate                       │   │
│   │ • Saturation: Resource usage (CPU/RAM/DB Pool)      │   │
│   └─────────────────────────────────────────────────────┘   │
│                                                             │
│   ┌─────────────────────────────────────────────────────┐   │
│   │ Service Level Objectives (SLOs)                     │   │
│   │ • Availability SLI: (Successful / Total) >= 99.9%   │   │
│   │ • Latency SLI: P99 Duration <= 200ms                │   │
│   │ • Error Budget: 0.1% allowable failure window       │   │
│   └─────────────────────────────────────────────────────┘   │
│                                                             │
│   ┌─────────────────────────────────────────────────────┐   │
│   │ Actionable Alerting with Runbook Links              │   │
│   │ • Alert fires ONLY when Error Budget is burning     │   │
│   │ • Direct link to incident-runbook.md in alert       │   │
│   └─────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
```

---

## 📁 Module Artifacts

1. **[`sli-slo-prometheus-rules.yaml`](sli-slo-prometheus-rules.yaml)**:
   * Codified `PrometheusRule` resource defining:
     * Availability SLI recording rule: `job:http_requests_success_ratio:rate5m`.
     * Latency SLI recording rule: `job:http_request_duration_seconds:p99_5m`.
     * Actionable alerts with severity and runbook URLs.
2. **[`incident-runbook.md`](incident-runbook.md)**:
   * Fast diagnostic commands (pod status, OOMKilled events, log filtering, rollout restarts) to minimize MTTR.

---

## 💡 Practical Learning Exercises

1. **Exercise 1 · PromQL Query Analysis**:
   * Study the availability ratio query in [`sli-slo-prometheus-rules.yaml`](sli-slo-prometheus-rules.yaml):
     ```promql
     sum(rate(http_requests_total{job="order-service", status!~"5.."}[5m]))
     /
     sum(rate(http_requests_total{job="order-service"}[5m]))
     ```
   * *Question*: Why does this query divide non-5xx requests by total requests over a 5-minute rolling window?
2. **Exercise 2 · Practice Incident Triage**:
   * Review [`incident-runbook.md`](incident-runbook.md). Follow the diagnostic commands sequentially.
   * *Question*: What is the first command you run to determine if a pod crashed due to an Out of Memory (OOM) event?

---

## ⚠️ Failure Modes & How the Platform Prevents Them

* **Silent Customer Degradation**: External API calls fail, but CPU is low so no infra alert fires. *Prevention: Availability SLI catches all 5xx spikes instantly.*
* **Unclear Escalation**: Pagers wake up engineers who have never seen the service before. *Prevention: Every alert includes the owner and exact runbook URL.*
