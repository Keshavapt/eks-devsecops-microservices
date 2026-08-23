# 🏗️ Build Plan — Three-Tier Architecture (AWS EKS / Terraform / CI-CD / GitOps)

> **Standalone task-tracking checklist** for the **future product building phase**.
> Pairs with [`t-3-architecture2.md`](t-3-architecture2.md) (design blueprint) — which stays clean.
>
> **Status legend:** `[ ]` not started · `[x]` done · `[~]` in progress
>
> **Repo root:** `three-tier-architecture-demo_1/` (new, greenfield — not yet created)
>
> **🔝 Progress status board (tick as you go):**
> - [x] **Stage 0** Bootstrap (repo, git, README, gitignore) — **DONE** (initial commit made 📤)
> - [ ] **Stage 1** 5 app services + docker compose — *scoped only, not written*
> - [~] **Stage 2** Infra base (VPC/SG/EC2) — *coded + module-split + validate ✓, **not applied to AWS***
> - [ ] **Stage 3** K8s manifests
> - [ ] **Stage 4** CI/CD
> - [ ] **Stage 5** ArgoCD
>
> **Decisions log (23-Aug):**
> - ✅ **Own Terraform modules** (`modules/`) — not the official `terraform-aws-modules` vpc/eks/iam.
> - ✅ **dev + prod = two region stacks** — same code + modules, region chosen in `terraform.tfvars`
>   (dev → `us-east-1`, prod → `us-west-2`).
> - ✅ S3 state lock = **S3 lockfile** (`use_lockfile`, DynamoDB locking is deprecated).
> - ✅ Network = **2 public + 2 private subnets**; private are NAT-only (no IGW), tagged `internal-elb`.

---

## Stage 0 — Project Bootstrap

- [x] 0.1  Repo root = **`projects/A-3Tier-Architecture`** (no separate repo needed) — `[x]` done
- [x] 0.2  `git init` in the repo — **done** (branch `master`, initial commit made)
- [x] 0.3  Create `README.md` — **done** (repo overview, links to blueprint + checklist)
- [x] 0.4  Create `.gitignore` (**before any code/secrets**) — **both repo-root + `IaaC/` done**
       - `.terraform/`, `*.tfstate`, `*.tfstate.backup`, `.terraform.lock.hcl` ✅
       - `*.pem`, `*.key`, `.env`, `credentials` ✅  (both `.pem` private keys excluded)
       - `terraform.dev.tfvars`, `terraform.prod.tfvars` ✅
       - `target/`, `node_modules/`, `dist/`, `*.class`, `*.log` ✅
       - `.DS_Store` ✅

> ✅ **Stage 0 gate MET:** repo exists (this dir), git initialized, `README.md` + `.gitignore` committed, **no secrets tracked** (confirmed: `.pem` files excluded). Done — first commit made.

### 📤 Git push note (Stage 0)
> No remote is configured yet. To push to GitLab, add your remote URL like this:
> ```bash
> git remote add origin <gitlab-repo-url>
> git push -u origin master
> ```
> You'll be told to push again after **each completed stage**.

---

## Stage 1 — Application Source (P0)

- [x] 1.0  **Scope decision (23-Aug):** 8 → **5 services** enough to prove the architecture (dev + learning). Value = CI/CD + deploy/cloud, not app logic.

**Services (5):**
- [ ] 1.1 `api-gateway` — entry point: auth, rate-limit, routing (no DB)
- [ ] 1.2 `user-service` — login/JWT → **PostgreSQL**
- [ ] 1.3 `catalog-service` — product catalog → **PostgreSQL**
- [ ] 1.4 `order-service` — orders/payments → **PostgreSQL**
- [ ] 1.5 `cart-service` — shopping cart → **Redis**

**Files to create:**
- [ ] 1.6 `src/pom.xml` — Maven parent
- [ ] 1.7 `src/api-gateway/` — gateway bootstrap
- [ ] 1.8 `src/{user,catalog,order,cart}-service/` — 4 skeletons (pom + `Application.java` + 1 REST controller)
- [ ] 1.9 `Dockerfile` ×5 — per-service image
- [ ] 1.10 `docker-compose.yml` — 5 services + PostgreSQL + Redis

### 🔎 Observability (CloudWatch) — planned across phases

| Layer | How it logs to AWS |
|---|---|
| App (EKS pods) | EKS **CloudWatch Observability addon** → per-service log group `/aws/eks/robot-shop/<svc>` (no agent needed) |
| EC2 runner / SonarQube | **unified CloudWatch agent** → log group |
| ALB | access logs → S3 + CloudWatch subscription filter |
| RDS / ElastiCache | DB engine logs + metrics → CloudWatch Logs/Metrics (free) |
| VPC Flow Logs | accepted/rejected packets → CloudWatch Logs (enable in VPC module) |
| CloudTrail | IAM/audit trail |

> ✅ **Stage 1 gate (pending):** 5 services boot locally via `docker compose up`; health endpoints respond; each emits **stdout logs** (captured by pod addon in Stage 3).

---

## Stage 2 — Infrastructure IaC (P1–P2, Terraform)

> **Refactored 23-Aug** — **decided: write our own local modules** (not official `terraform-aws-modules`), and **dev + prod as two region stacks** driven by `terraform.tfvars`.

**Code layout (current, validated `terraform validate` ✓):**

```
IaaC/
├── main.tf                  # thin composition root → calls modules
├── variables.tf             # declares every input (values live in tfvars)
├── provider.tf              # aws provider region + default_tags
├── backend.tf               # S3 remote-state backend (bucket must pre-exist)
├── data.tf                  # artifacts bucket (non-state) + versioning
├── outputs.tf               # vpc/subnet/runner sonarqube outputs
├── terraform.tfvars         # ← ALL values here (region, cidrs, azs, ami, ports)
├── .gitignore
└── modules/
    ├── vpc/        main + variables + outputs   # VPC, 2 pub + 2 priv, IGW, NAT, route tables
    ├── security/   main + variables + outputs   # runner SG: 22 + 9000 ingress(restricted) egress all
    └── compute/    main + variables + outputs   # keypair + AMI data + EC2 runner
```

**Refactor checklist (done items marked `[x]`):**
- [x] 2.1 Split flat resources into `modules/{vpc, security, compute}`
- [x] 2.2 Rename `vairable.tf` → `variables.tf`
- [x] 2.3 Move all values from `variables.tf` defaults → `terraform.tfvars`
- [x] 2.4 Fix `aws_eip` (was broken NAT ref) + rename `nat1`→`nat`
- [x] 2.5 Make 2 subnets **private** (`internal-elb` tag, no public IP)
- [x] 2.6 Restrict SSH:22 / SonarQube:9000 from `0.0.0.0/0` → tfvars CIDR *(placeholder to replace)*
- [x] 2.7 `terraform fmt -recursive` + `validate` — **valid ✅** (full `apply` still pending)
- [ ] 2.8 Create S3 state bucket `kpt-firstvpc` → `terraform init -migrate-state` → first `apply` — **blocked: bucket not created**
- [ ] 2.9 Add EKS + IAM roles + ALB + RDS/ElastiCache — next build milestone

> ✅ **Terraform reorg gate:** config `validate`s with 0 errors ✅; not yet applied because the S3 state bucket `kpt-firstvpc` must be created first.

### Stage 2 file map (original blueprint order, now equal to module split)

| # | File | Purpose |
|---|---|---|
| 2.1 | `infra/variables.tf` | CIDRs, names, AZs, instance types, AMI (values in tfvars) |
| 2.2 | `infra/backend.tf` | S3 remote-state + S3 lockfile (DynamoDB locking deprecated) |
| 2.3 | `infra/provider.tf` | AWS provider region + default_tags |
| 2.4 | `infra/modules/vpc/` | VPC, 2 public + 2 private subnets, IGW, NAT, route tables (ELB/internal-elb tags) |
| 2.5 | `infra/modules/security/` | runner SG, 22 + 9000 inbound restricted, egress all |
| 2.6 | `infra/modules/compute/` | EC2 CI runner + keypair + AMI data-source |
| 2.7 | `infra/eks.tf` (future) | EKS control plane v1.30 + IAM role / OIDC (IRSA) + eAccess entries + nodegroup |
| 2.8 | `infra/modules/alb.tf` (future) | Internet-facing ALB → EKS ingress |
| 2.9 | `infra/modules/data.tf` (stateful) | RDS PostgreSQL Multi-AZ + ElastiCache Redis (private subnets) + S3 buckets |
| 2.10 | `infra/outputs.tf` | Export runner IP, SonarQube URL, cluster IDs, DNS |
| 2.11 | `infra/terraform.tfvars` | Values/secrets — **gitignored** |

---

## Stage 3 — Kubernetes Deployment Manifests (P3)

- [ ] 3.1 `K8s/base/00-namespace.yaml` — `robot-shop` namespace
- [ ] 3.2 `K8s/base/01-database/*.yaml` — dev fallback statefulsets (Mongo/Redis/MySQL) **or** point to RDS
- [ ] 3.3 `K8s/base/02-backend/<svc>/*` — per service: `deployment.yaml`, `service.yaml`, `configmap.yaml`, `secret.yaml`, `hpa.yaml`
- [ ] 3.4 `K8s/base/03-frontend/*` — Web UI + ingress route
- [ ] 3.5 `K8s/helm/Chart.yaml` — Helm chart
- [ ] 3.6 `K8s/helm/values.yaml` — per-env overrides
- [ ] 3.7 `K8s/helm/templates/*` — pod templates

> ✅ **Stage 3 gate (pending):** `kubectl get pods -n robot-shop` → all services **Running/Ready** (readiness probes passing); internal services reachable via ClusterIP.

---

## Stage 4 — CI/CD Pipeline (P5)

- [ ] 4.1 `.gitlab-ci.yml` — 5 stages: compile/test → SonarQube gate → Trivy → Docker build → push (tag = `$CI_COMMIT_SHORT_SHA`, never `latest`)
- [ ] 4.2 `sonar-project.properties` — quality-gate config

> ✅ **Stage 4 gate (pending):** pipeline runs **5 stages green**; immutable image tag pushed to Docker Hub / ECR.

---

## Stage 5 — GitOps Continuous Delivery (P6)

- [ ] 5.1 `argocd/application.yaml` — CRD pointing at `K8s/helm/` → ArgoCD sync to `robot-shop`
- [ ] 5.2 `README` runbook update — handoff + hardening notes

> ✅ **Stage 5 gate (pending):** ArgoCD syncs from `K8s/helm/`; cluster drift auto-corrected; auto-prune kept **off** until stable.

---

## Guardrails to honor throughout

- [ ] Separate kubeconfig paths: `~/.kube/config-local` vs `~/.kube/config-aws`
- [x] S3 + server-side encryption + **S3 lockfile** (`use_lockfile = true`; DynamoDB deprecated) — *encoded in `backend.tf`*
- [ ] Deterministic image tags (`$CI_COMMIT_SHORT_SHA` / semantic) — never `latest`
- [ ] Explicit requests/limits + `livenessProbe` / `readinessProbe` on every pod
- [x] Least-privilege networking: restrict SSH (22) + SonarQube (9000) to authorized CIDRs *(placeholder CIDRs to replace)*
- [x] `prevent_destroy` + `ignore_changes` on the EC2 runner — *encoded in `compute` module*
