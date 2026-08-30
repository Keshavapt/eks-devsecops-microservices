# 🏗️ Three-Tier Architecture on AWS EKS — Terraform · CI/CD · GitOps

![stage](https://img.shields.io/badge/stage-stage2--infra%20%2B%20k8s%20coded-blue)
![terraform](https://img.shields.io/badge/IaC-Terraform%20%7E%3E5.0-844FBA?logo=terraform&logoColor=white)
![k8s](https://img.shields.io/badge/orchestrator-EKS%20v1.30-326CE5?logo=kubernetes&logoColor=white)
![ci](https://img.shields.io/badge/CI-GitLab%20CI-FC6D26?logo=gitlab&logoColor=white)
![gitops](https://img.shields.io/badge/GitOps-ArgoCD-EF7B4D?logo=argo&logoColor=white)
![docker](https://img.shields.io/badge/images-ECR%20%3A1.0.0-2496ED?logo=amazonaws&logoColor=white)
![cost](https://img.shields.io/badge/cost-two--mode%20~%2463%2Fmo-green)

> **API Gateway–fronted 3-tier microservices platform** on **AWS EKS**, provisioned with
> **Terraform**, shipped through **GitLab CI** and **ArgoCD**.
>
> **Repo:** [`gitlab.com/ptkesava/a-3tier-architecture`](https://gitlab.com/ptkesava/a-3tier-architecture) · branch `stage2`
>
> ```bash
> git clone https://gitlab.com/ptkesava/a-3tier-architecture.git
> ```

---

## High-level architecture

```
 Developer (macOS) ──► AWS VPC via Terraform        Git ──► GitLab CI
     (VPC 10.0.0.0/16)                               compile → test → SonarQube → Trivy → Docker push
   2 public subnets  (IGW): ALB + EC2 CI Runner                    ▼
   2 private subnets (NAT): EKS nodes + DBs          Registry (ECR :1.0.0, immutable tags)
                         │                                          ▼
                         │                              ArgoCD GitOps ──► EKS cluster (robot-shop)
                         ▼
         3-TIER: Web UI → 5 microservices → PostgreSQL / Redis
```

- **Tier 1** — Web / Ingress: `web-ui` (nginx :8085) pushed via ALB (in-cluster Load Balancer Controller, `Ingress`-driven — never in Terraform)
- **Tier 2** — 5 microservices: `api-gateway`, `auth-service`, `product-service`, `payment-service`, `notification-service` (deployments + services + configmaps + HPA)
- **Tier 3** — Data: PostgreSQL (RDS) + Redis (ElastiCache), AWS-managed — bridged into the cluster with `ExternalName` Services (no DB pods)

## Highlights

- **Terraform modules:** `vpc`, `security`, `compute`, `iam`, `eks`, `alb`, `data` — S3 remote state + S3 lockfile, `prevent_destroy` guardrails
- **Two deployment paths:** YAML-first (`kubectl apply -Rf K8s/`) or parameterised **Helm chart** (`K8s/helm`, dev/prod values)
- **Cost-controlled:** two-mode workflow — EKS destroyed between deploys (≈$170/mo → ≈$63/mo), one-command teardown (`./scripts/teardown-all.sh`)
- **Immutable images:** VERSION → git tag → SHA tag chain; 6 images live in ECR (`:1.0.0`)
- **Live (dev, us-east-1):** VPC `vpc-0197ba9cff7dec066` · cluster `EKS_three_tier_architecture` · runner `3.238.75.49` (SonarQube :9000)

## Docs

| Doc | What it is |
|---|---|
| [`RUNBOOK.md`](RUNBOOK.md) | **Step-by-step execution commands** — cloud bring-up, ECR push, LBC wiring, cost workflows (pause/teardown), local dev |
| [`BUILD-PLAN.md`](BUILD-PLAN.md) | **Machine-parseable task checklist** — YAML stages/tasks tagged with skill IDs + stage gates |
| [`issues_faced.md`](issues_faced.md) | **Debug log** — every issue hit, root cause, fix & lesson (living doc) |
| [`t-3-architecture2.md`](t-3-architecture2.md) | **Design blueprint** — full architecture, toolchain, phases, guardrails |
| [`ARCHITECTURE.md`](ARCHITECTURE.md) | Research/design notes (reference only) |

## Repository structure

```
├── RUNBOOK.md               # execution commands, cost workflows, local dev
├── BUILD-PLAN.md            # machine-parseable task checklist (skill-tagged)
├── backend/                 # 5 standalone Spring Boot microservices (own pom each)
│   ├── api-gateway/  auth-service/  product-service/  payment-service/  notification-service/
├── frontend/web-ui/         # thin nginx dashboard :8085
├── common/                  # shared lib: image-tag.sh, gitlab-ci-build.yml
├── scripts/                 # build-all.sh / test-all.sh / teardown-all.sh
├── IaaC/                    # Terraform — main.tf composition root + modules/{vpc,security,compute,iam,eks,alb,data}
│   ├── environments/        # dev.backend.hcl / prod.backend.hcl
│   └── policies/            # least-privilege IAM for terraform-dev
├── K8s/                     # manifests: namespace, postgres/redis (ExternalName), backend/, frontend/,
│   ├── ingress.yaml         #   alb-controller/, helm/ chart (values-{dev,prod}.yaml)
└── .gitlab-ci.yml           # CI pipeline (Stage 4, work-in-progress)
```

> **Repo topology:** single repo now; each service folder mirrors a future GitLab project
> (mechanical split when per-service access control is needed).

## Current status

| Stage | Status |
|---|---|
| 0 · Bootstrap · 1 · App services | ✅ done — 5/5 health checks PASS on `:1.0.0` |
| 2 · Infra | ✅ applied 27-Aug — cluster live (AL2023, v1.30); ⚠️ data module pending |
| 3 · K8s manifests + Helm | [~] coded, images in ECR — deploy pending (DB endpoints + LBC role-arn) |
| 4 · CI/CD · 5 · ArgoCD | ⬜ not started |

**Next up:** implement `IaaC/modules/data/` → fill DB endpoints → wire LBC role-arn → deploy → then Stage 4 CI/CD.

> ⚠️ **Secrets:** all `*.pem`, `*.key`, `.env` are gitignored — never commit keys/credentials.
