# 🏗️ Three-Tier Architecture on AWS EKS — Terraform · CI/CD · GitOps

> **API Gateway–fronted 3-tier microservices platform** on **AWS EKS**, provisioned with **Terraform**, shipped through **GitLab CI** and **ArgoCD**.

This repository is the **team implementation workspace** for the complete AWS reference architecture:

| Doc                                            | What it is                                                                           |
| ---------------------------------------------- | ------------------------------------------------------------------------------------ |
| [`t-3-architecture2.md`](t-3-architecture2.md) | **Design blueprint** — full architecture, toolchain, repo layout, phases, guardrails |
| [`BUILD_PLAN.md`](BUILD_PLAN.md)               | **Living task checklist** — tick stages as they complete (6 stages + guardrails)     |
| [`ARCHITECTURE.md`](ARCHITECTURE.md)           | Research/design notes (reference only)                                               |
| [`IaaC/`](IaaC/)                               | **Terraform** — root config + `modules/{vpc, security, compute}`                     |
| [`K8s/`](K8s/)                                 | Kubernetes deployment manifests **(Stage 3, not started)**                           |

---

## High-level architecture

```
Developer (macOS) ──► AWS VPC via Terraform      │   Git ──► GitLab CI
              (VPC 10.0.0.0/16)                  │    compile → test → SonarQube → Trivy → Docker push
  2 public subnets  (IGW): ALB + EC2 CI Runner    │              ▼
  2 private subnets (NAT): EKS nodes + DBs        │         Registry (Docker Hub / ECR)
                       │                         │              ▼
                       │                     ArgoCD GitOps ──► EKS cluster (robot-shop)
                       ▼
              3-TIER: Web UI → 5 microservices → PostgreSQL / Redis
```

- **Tier 1** — Web / Ingress (frontend pushed via ALB)
- **Tier 2** — 5 microservices: `api-gateway`, `user`, `catalog`, `order`, `cart`
- **Tier 3** — Data: PostgreSQL (RDS) + Redis (ElastiCache)

---

## Repository structure

```
├── ARCHITECTURE.md   # research/design note
├── BUILD_PLAN.md     # task-tracking checklist (tick as you go)
├── t-3-architecture2.md  # full design blueprint
├── IaaC/             # Terraform (current work — infra base)
│   ├── main.tf       # module composition
│   ├── variables.tf  # inputs (values in tfvars)
│   ├── provider.tf   # aws provider
│   ├── backend.tf    # S3 remote state
│   ├── data.tf       # artifacts bucket
│   ├── outputs.tf
│   ├── terraform.tfvars  # values (gitignored)
│   └── modules/{vpc, security, compute}/
├── src/              # application source (Stage 1)
│   ├── pom.xml       # maven parent aggregator
│   ├── backend/{api-gateway, user, catalog, order, cart}-service/
│   ├── frontend/     # web UI (thin)
│   └── common/       # shared code (future → separate project)
├── ci/templates/     # reusable pipeline includes (Stage 4)
└── K8s/              # Kubernetes manifests (Stage 3)
```

> **Repo topology:** single repo now; `src/` folders **mirror future GitLab projects** so we can
> split folder→project mechanically when per-service access control is needed.

---

## Toolchain

| Area                    | Tool                                 |
| ----------------------- | ------------------------------------ |
| IaC                     | Terraform ≥ 1.5 · AWS provider ~>5.0 |
| VCS/CI                  | GitLab CI                            |
| Code quality / security | SonarQube :9000 · Trivy              |
| Orchestration           | Kubernetes (EKS) v1.30 · Helm        |
| GitOps                  | ArgoCD                               |
| Observability           | CloudWatch (logs/metrics)            |

---

## Build progress (checklist in `BUILD_PLAN.md`)

| Stage              | Status                                                                |
| ------------------ | --------------------------------------------------------------------- |
| 0 · Bootstrap      | ✅ **done** — repo + git + README + `.gitignore`, initial commit made |
| 1 · 5 app services | not started                                                           |
| 2 · Infra base     | `[~]` coded + validate ✓; **not applied** (S3 bucket pending)         |
| 3 · K8s manifests  | not started                                                           |
| 4 · CI/CD          | not started                                                           |
| 5 · ArgoCD         | not started                                                           |

**Immediate next step (Stage 2):** create S3 state bucket `kpt-devvpc`, then `terraform init -migrate-state` → first `apply` (dev region `us-east-1`).

---

## Running locally (future, Stage 1)

```
docker compose up   # 5 services + PostgreSQL + Redis
```

---

> ⚠️ **Secrets:** all `*.pem`, `*.key`, `.env` are gitignored — never commit keys/credentials.
