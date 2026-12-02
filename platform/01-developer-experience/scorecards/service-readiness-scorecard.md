# 📊 Production Service Readiness Scorecard

Every microservice onboarded to the Internal Developer Platform (IDP) must pass the automated maturity scorecard before being granted production deployment authorization.

---

## 🏆 Scoring Rubric (Target: Level 3+ for Production)

| Category | Level 1 (Bronze - Lab) | Level 2 (Silver - Staging) | Level 3 (Gold - Production Ready) |
|---|---|---|---|
| **Ownership** | GitHub/GitLab repo exists | Backstage `catalog-info.yaml` with named owner | On-call PagerDuty rotation & runbook URL verified |
| **Observability** | Console stdout logs | Prometheus `/actuator/prometheus` endpoint | Grafana 4 Golden Signals dashboard + SLI/SLO alerts |
| **Security** | Dockerfile builds locally | Trivy image scan with 0 CRITICAL CVEs | Cosign image signing + non-root container + Syft SBOM |
| **Reliability** | Single replica deployment | Readiness & Liveness probes configured | PodDisruptionBudget (PDB) + HPA + Multi-AZ affinity |
| **Secret Mgmt** | Environment variables (.env) | Kubernetes Secrets | Dynamic sync via External Secrets Operator (ESO) |

---

## 📋 Evaluation Checklist

- [ ] **Catalog Metadata**: `catalog-info.yaml` valid against Backstage v1alpha1 spec.
- [ ] **Health Probes**: Explicit `/health/liveness` and `/health/readiness` targets.
- [ ] **Security Context**: `runAsNonRoot: true`, `allowPrivilegeEscalation: false`, `readOnlyRootFilesystem: true`.
- [ ] **SLO Definition**: 99.9% availability target codified in `prometheus-rules.yaml`.
- [ ] **Automated Rollback**: Validated health-check rollback path in GitOps ArgoCD.
