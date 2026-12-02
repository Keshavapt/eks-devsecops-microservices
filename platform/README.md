# 🛠️ Internal Developer Platform (IDP) & Platform Engineering Track

> **Production Blueprint for Platform Engineering & Developer Enablement**
> Providing automated golden paths, self-service infrastructure, declarative GitOps promotion, zero-trust Kubernetes tenancy, proactive SRE observability, and FinOps governance.

---

## 📚 Documentation & Learning Navigation

| Document | Purpose |
|---|---|
| 🏛️ **[`ARCHITECTURE.md`](ARCHITECTURE.md)** | **Master System Architecture** — Platform as a Product philosophy, full workload lifecycle, and persona matrix |
| 🧭 **[`STEP-BY-STEP-GUIDE.md`](STEP-BY-STEP-GUIDE.md)** | **Complete Learning Roadmap** — 6-phase progressive hands-on journey, experiments, and self-assessments |
| 📋 **[`00-progress-tracker.md`](00-progress-tracker.md)** | **Progress & Verification Tracker** — Verification commands and milestone status |

---

## 🏛️ Platform Architecture Overview

```
                        Developer (Self-Service)
                                   │
                 ┌─────────────────┴─────────────────┐
                 ▼                                   ▼
      Backstage Service Catalog             Golden Path Template
      (catalog-info.yaml & Scorecard)       (Cookiecutter Scaffolding)
                 │                                   │
                 └─────────────────┬─────────────────┘
                                   ▼
                         GitLab / GitHub Repo
                     (Source Code + Dockerfile)
                                   │
                     CI Pipeline (Cosign + Syft SBOM)
                                   │
                                   ▼
                 GitOps Repository (Kustomize Overlays)
               ┌──────────────┬──────────────┬──────────────┐
               ▼              ▼              ▼              ▼
           Dev Env       Staging Env      Prod Env       ArgoCD
               │              │              │              │
               └──────────────┴──────┬───────┴──────────────┘
                                     ▼
                      Kubernetes Platform Foundation
   ┌──────────────────────────────────────────────────────────────────┐
   │ Tenancy (Quotas, LimitRanges) │ Zero-Trust NetworkPolicies       │
   │ Kyverno Policy Enforcement    │ External Secrets Operator (ESO)  │
   │ SRE: Prometheus SLIs/SLOs     │ Grafana Golden Signals Dashboard │
   │ Karpenter Dynamic Autoscaling │ Kubecost FinOps Tagging          │
   └──────────────────────────────────────────────────────────────────┘
```

---

## 📁 Repository Modules & Implemented Artifacts

| Pillar | Directory | Concrete Artifacts & Deliverables |
|---|---|---|
| **01. Developer Experience** | [`01-developer-experience/`](01-developer-experience/) | • Backstage `catalog-info.yaml`<br>• Golden Path Microservice Template (`template.yaml`, Dockerfile, Makefile)<br>• Production Readiness Scorecard (`scorecard.md`) |
| **02. GitOps & Environments** | [`02-gitops-and-environments/`](02-gitops-and-environments/) | • Multi-environment Kustomize overlays (`dev`, `staging`, `prod`)<br>• ArgoCD `ApplicationSet` manifest<br>• Promotion & Automated Rollback Runbook |
| **03. Kubernetes Platform** | [`03-kubernetes-platform/`](03-kubernetes-platform/) | • Multi-tenant Namespace baseline (ResourceQuotas, LimitRanges)<br>• Default-Deny NetworkPolicy with explicit egress<br>• Workload Hardening Standard (PDB, Non-root SecurityContext) |
| **04. Observability & SRE** | [`04-observability-and-sre/`](04-observability-and-sre/) | • Prometheus SLI/SLO Alerting Rules (99.9% availability, P99 latency)<br>• Grafana 4 Golden Signals Dashboard JSON<br>• Incident Response & Triage Runbook |
| **05. Security & Governance** | [`05-security-and-governance/`](05-security-and-governance/) | • Kyverno ClusterPolicy suite (Disallow privileged, enforce read-only root fs)<br>• Cosign keyless signing & Syft SBOM pipeline<br>• External Secrets Operator (ESO) + AWS/Vault integration |
| **06. Reliability & FinOps** | [`06-reliability-and-finops/`](06-reliability-and-finops/) | • FinOps Cost-Allocation Labeling standard & Kubecost budget alerts<br>• Karpenter NodePool autoscaling + HPA custom metric configuration<br>• Velero Disaster Recovery (DR) & Cluster Backup/Restore Plan |

---

## 🎯 Progressive Learning & Execution Roadmap

- [x] **Milestone 1 · DevEx & Service Catalog**: Scaffold new microservices in < 5 mins via standardized Golden Path templates and track ownership via Backstage catalog metadata.
- [x] **Milestone 2 · Declarative GitOps Delivery**: Promote workloads safely across Dev $\rightarrow$ Staging $\rightarrow$ Production with auditable pull requests and one-click rollback.
- [x] **Milestone 3 · Secure Kubernetes Multi-Tenancy**: Enforce compute quotas, network boundaries, and non-root execution by default.
- [x] **Milestone 4 · Production SRE & Observability**: Define SLIs/SLOs, visualize Golden Signals, and establish blameless incident response runbooks.
- [x] **Milestone 5 · Supply Chain & Policy as Code**: Block unverified container images, generate SBOMs, and dynamically inject secrets without hardcoded credentials.
- [x] **Milestone 6 · FinOps & Disaster Recovery**: Optimize cloud compute costs with Karpenter and ensure business continuity with automated Velero backups.

---

## ⚖️ Architectural Decision Frameworks

### 1. Platform as a Product vs Ticket Ops
* **Anti-Pattern (Ticket Ops)**: Developers submit Jira tickets to create a database, open a firewall port, or deploy an image. Platform engineers act as manual gatekeepers.
* **Platform as a Product (IDP)**: Platform engineers build self-service Golden Paths, automated policy admission webhooks, and catalog metadata so developers safely ship their own services.

### 2. Guardrails (Policy as Code) vs Gatekeeping
* **Hard Gatekeeping**: Manual approvals and security sign-offs causing multi-week release delays.
* **Automated Guardrails**: Declarative admission controllers (e.g., Kyverno / OPA Gatekeeper) that validate manifests during CI linting and reject non-compliant workloads at cluster admission.

### 3. SRE Observability: The 4 Golden Signals
* **Latency**: Time taken to service a request (differentiating successful vs failed request latency).
* **Traffic**: Demand placed on the system (e.g., HTTP requests per second, I/O rates).
* **Errors**: Rate of requests failing explicitly (HTTP 500s) or implicitly (wrong content returned).
* **Saturation**: How full the most constrained system resource is (CPU, Memory, connection pool).

---

## 🔍 The 4 Architectural Questions for Every Component

When designing or evaluating any platform component, always verify:

1. **Failure Domain**: *If this component crashes, what else breaks? Does the entire system go down, or does it degrade gracefully?*
2. **State Location**: *Where is the data stored? If this instance is destroyed right now, what is lost?*
3. **Traffic Path**: *Draw the packet flow from client browser $\rightarrow$ DNS $\rightarrow$ Load Balancer $\rightarrow$ Ingress $\rightarrow$ Service $\rightarrow$ Pod $\rightarrow$ Database.*
4. **Security Boundary**: *Who is allowed to talk to this component, and how is that identity verified?*
