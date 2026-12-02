# 🚨 SRE Incident Triage & Root Cause Analysis (RCA) Runbook

---

## 1. Golden Signals Quick Checklist

When an on-call alert fires for `OrderServiceHighErrorRate` or `OrderServiceHighLatencyP99`:

| Golden Signal | Query / Target | Triage Command |
|---|---|---|
| **Latency** | P95 & P99 response times | `sum(rate(http_request_duration_seconds_sum[5m])) / sum(rate(http_request_duration_seconds_count[5m]))` |
| **Traffic** | Requests per second (RPS) | `sum(rate(http_requests_total[1m]))` |
| **Errors** | HTTP 5xx rate | `sum(rate(http_requests_total{status=~"5.."}[1m]))` |
| **Saturation** | CPU & Memory usage vs limits | `sum(container_memory_working_set_bytes{container="app"}) by (pod)` |

---

## 2. Fast Diagnostic Commands

```bash
# 1. Check pod status and recent restarts
kubectl get pods -n team-checkout -l app.kubernetes.io/name=order-service

# 2. Check for OOMKilled or CrashLoopBackOff events
kubectl describe pod -n team-checkout -l app.kubernetes.io/name=order-service | grep -A 5 -E "(State|Last State|Events)"

# 3. Stream live application error logs
kubectl logs -n team-checkout -l app.kubernetes.io/name=order-service --tail=100 -f | grep -i "error"

# 4. Emergency restart if stuck in deadlock
kubectl rollout restart deployment/order-service -n team-checkout
```
