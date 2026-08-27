# 🏗️ Build Plan — Three-Tier Architecture (AWS EKS / Terraform / CI-CD / GitOps)

> **Standalone task-tracking checklist** for the **future product building phase**.
> Pairs with [`t-3-architecture2.md`](t-3-architecture2.md) (design blueprint) — which stays clean.
>
> **Status legend:** `[ ]` not started · `[x]` done · `[~]` in progress
>
> **Repo root:** `projects/A-3Tier-Architecture` (git repo → origin `gitlab.com/ptkesava/a-3tier-architecture`)
>
> **🔝 Progress status board (tick as you go):**
>
> - [x] **Stage 0** Bootstrap (repo, git, README, gitignore) — **DONE** (initial commit made 📤)
> - [x] **Stage 1** 6 containerized components (5 backends + web-ui) - DONE 24-Aug: code+tests, Dockerfiles, VERSION scheme, build/test scripts
> - [~] **Stage 2** Infra (VPC/SG/EC2 → EKS/ALB/RDS/Redis) — \*coded + validate ✓ **27-Aug**, **not yet applied to AWS\***
> - [~] **Stage 3** K8s manifests — **all coded 27-Aug**: namespace + data tier + alb-controller + 5 backends + frontend + ingress
>   **+ full Helm chart** (`K8s/helm/`, lint ✓ dev/prod template ✓). Gate pending cluster apply.
> - [ ] **Stage 4** CI/CD
> - [ ] **Stage 5** ArgoCD
>
> **Decisions log (23-Aug):**
>
> - ✅ **Own Terraform modules** (`modules/`) — not the official `terraform-aws-modules` vpc/eks/iam.
> - ✅ **dev + prod = two region stacks** — same code + modules, region chosen in `terraform.tfvars`
>   (dev → `us-east-1`, prod → `us-west-2`).
> - ✅ S3 state lock = **S3 lockfile** (`use_lockfile`, DynamoDB locking is deprecated).
> - ✅ Network = **2 public + 2 private subnets**; private are NAT-only (no IGW), tagged `internal-elb`.
> - ✅ **Repo topology = single repo now, split later** — `src/` folders mirror future GitLab projects

- ✅ **Service rename (24-Aug):** user->auth | catalog->product | order->payment | cart->notification -- enterprise-neutral, resume-aligned
- ✅ **Image slim-down (24-Aug):** runtime amazoncorretto:17 (JDK) -> eclipse-temurin:17-jre -- 785->488MB (-38%) per image, compressed ~229->~142MB; 5/5 health checks PASS; next rung: jlink custom runtime (~100MB target)
- u2705 **Tag policy (24-Aug):** resolve chain = VERSION file -> git tag (v stripped) -> commit SHA -> latest (fallback ONLY, never deploy :latest). Shared lib: common/image-tag.sh (sourced by scripts/build-all.sh); CI mirror: common/gitlab-ci-build.yml (wired Stage 4). Opt-in dev alias via ALIAS_LATEST=1
  > (backend per-service subdirs, common, frontend). Per-service pipelines via `rules:changes` + CI includes.
  > When access isolation is needed → split folder→project mechanically.

---

## Stage 0 — Project Bootstrap

- [x] 0.1 Repo root = **`projects/A-3Tier-Architecture`** (no separate repo needed) — `[x]` done
- [x] 0.2 `git init` in the repo — **done** (branch `master`, initial commit made)
- [x] 0.3 Create `README.md` — **done** (repo overview, links to blueprint + checklist)
- [x] 0.4 Create `.gitignore` (**before any code/secrets**) — **both repo-root + `IaaC/` done** - `.terraform/`, `*.tfstate`, `*.tfstate.backup`, `.terraform.lock.hcl` ✅ - `*.pem`, `*.key`, `.env`, `credentials` ✅ (both `.pem` private keys excluded) - `terraform.dev.tfvars`, `terraform.prod.tfvars` ✅ - `target/`, `node_modules/`, `dist/`, `*.class`, `*.log` ✅ - `.DS_Store` ✅

> ✅ **Stage 0 gate MET:** repo exists (this dir), git initialized, `README.md` + `.gitignore` committed, **no secrets tracked** (confirmed: `.pem` files excluded). Done — first commit made.

### 📤 Git push workflow (per the agreed stage-branch model)

> GitLab remote already configured: `origin → gitlab.com/ptkesava/a-3tier-architecture`.
> `main` is the protected default. **We work only on stage branches:**
>
> ```bash
> # stage branches: stage1, stage2, … (never commit directly to main)
> git checkout -b stage1        # (currently on stage1)
> git push -u origin stage1     # push as you complete work
> ```
>
> When a stage is done → open a **Merge Request `stageN → main`** in GitLab (merge happens there).
> I'll prompt you when it's time to push.

---

## Stage 1 — Application Source (P0)

- [x] 1.0 **Scope decision (23-Aug):** 8 → **5 services** enough to prove the architecture (dev + learning). Value = CI/CD + deploy/cloud, not app logic.
- [x] 1.1 **Repo topology decision (23-Aug):** single repo now — `src/` folders **mirror future GitLab projects** so the split later is mechanical.

**Skeleton layout (agreed):**

```text
src/                                    # application source (Stage 1)
├── pom.xml                             # maven parent aggregator
├── backend/                            # future → one GitLab project per service
│   ├── api-gateway/    pom + app + 1 controller
│   ├── auth-service/   (…)
│   ├── product-service/(…)
│   ├── payment-service/  (…)
│   └── notification-service/   (…)
├── frontend/                           # future → frontend project
│   └── xyz/                            # web UI (thin)
└── common/                             # future → common project (shared code)
ci/templates/                           # reusable pipeline includes (Stage 4)
```

| Folder (now)                   | Future GitLab project                          | When it splits              |
| ------------------------------ | ---------------------------------------------- | --------------------------- |
| `backend/api-gateway`          | `api-gateway`                                  | needs own access control    |
| `backend/auth-service`         | `auth-service`                                 | ↑                           |
| `backend/product-service`      | `product-service`                              | ↑                           |
| `backend/payment-service`      | `payment-service`                              | ↑                           |
| `backend/notification-service` | `notification-service`                         | ↑                           |
| `frontend/xyz`                 | `frontend`                                     | ↑                           |
| `common/`                      | `common`                                       | when 2+ services reuse code |
| `ci/templates/`                | stays in repo root (or moves with deploy repo) | Stage 4                     |

**Services (5):**

- [x] 1.2 `api-gateway` — entry point (no DB) — **done 24-Aug:** code + tests + multi-stage Dockerfile; image built & runtime-verified locally (`Gateway is OK`, `/actuator/health` UP)
- [x] 1.3 `auth-service` — login/JWT → **PostgreSQL** — code + Dockerfile ✅ 24-Aug
- [x] 1.4 `product-service` — product catalog → **PostgreSQL** — code + Dockerfile ✅ 24-Aug
- [x] 1.5 `payment-service` — orders/payments → **PostgreSQL** — code + Dockerfile ✅ 24-Aug
- [x] 1.6 `notification-service` — shopping cart → **Redis** — code + Dockerfile ✅ 24-Aug
- [x] 1.6.1 `frontend/web-ui` — thin static dashboard on **nginx :8085** (single-stage image, envsubst PORT template) — done 24-Aug; built & page/cache-header verified

**Files to create:**

- [x] 1.7 ~~Maven parent pom~~ **dropped 24-Aug:** each service = standalone Boot app w/ own pom (mirrors future repo-per-service split)
- [x] 1.8 per-service `pom.xml` (×5) — module poms inheriting parent ✅ 24-Aug
- [x] 1.9 per-service `src/main/java/…/Application.java` + 1 REST controller (×5) ✅ 24-Aug
- [x] 1.10 `Dockerfile` ×5 — per-service image (multi-stage, tagged by CI) — **all 5 done 24-Aug:** multi-stage builds; runtime = amazoncorretto:17 (AWS-native pick); 4/4 images built & health-verified locally
- [x] 1.11 ~~docker-compose~~ DROPPED 24-Aug -> replaced by VERSION-tagged images + scripts/test-all.sh gate. K8s deployment MOVED TO STAGE 3 (user-led; rule: each concern its own file - deployment.yaml / service.yaml / config separate)
- [x] 1.12 ~~ci/templates scaffold~~ DROPPED 24-Aug -- nothing to abstract until Stage 4 pipelines exist

### 🔎 Observability (CloudWatch) — planned across phases

| Layer                  | How it logs to AWS                                                                                           |
| ---------------------- | ------------------------------------------------------------------------------------------------------------ |
| App (EKS pods)         | EKS **CloudWatch Observability addon** → per-service log group `/aws/eks/robot-shop/<svc>` (no agent needed) |
| EC2 runner / SonarQube | **unified CloudWatch agent** → log group                                                                     |
| ALB                    | access logs → S3 + CloudWatch subscription filter                                                            |
| RDS / ElastiCache      | DB engine logs + metrics → CloudWatch Logs/Metrics (free)                                                    |
| VPC Flow Logs          | accepted/rejected packets → CloudWatch Logs (enable in VPC module)                                           |
| CloudTrail             | IAM/audit trail                                                                                              |

> ✅ **Stage 1 gate - MET 24-Aug:** local proof = scripts/test-all.sh -> 5/5 PASS on :1.0.0 images. K8s manifests deferred to Stage 3 by design.

---

## Stage 2 — Infrastructure IaC (P1–P2, Terraform)

> **Refactored 23-Aug** — **decided: write our own local modules** (not official `terraform-aws-modules`), and **dev + prod as two region stacks** driven by `terraform.tfvars`.

**Code layout (current, validated `terraform validate` ✓):**

```
IaaC/
├── main.tf                  # thin composition root → calls modules
├── variables.tf             # every input (values live in tfvars)
├── provider.tf              # aws provider region + default_tags
├── backend.tf               # S3 remote-state backend (bucket must pre-exist)
├── data.tf                  # artifacts bucket (non-state) + versioning
├── outputs.tf               # vpc/subnet/runner sonarqube outputs
├── terraform.tfvars         # ← ALL values here (region, cidrs, azs, ami, ports)
├── .gitignore
└── modules/
    ├── vpc/        main+variables+outputs   # VPC, 2 pub + 2 priv, IGW, NAT, route tables
    ├── security/   main+variables+outputs   # runner SG: 22 + 9000 ingress(restricted) egress all
    ├── compute/    main+variables+outputs   # keypair + AMI data + EC2 runner
    ├── iam/        main+variables+outputs   # EKS cluster + node roles + instance profile [CODED 27-Aug]
    ├── eks/        main+variables+outputs   # EKS v1.30 + nodegroup + OIDC/IRSA + addons [CODED 27-Aug]
    ├── alb/        main+variables+outputs   # LB-controller IRSA role (in-cluster deploy → K8s) [CODED 27-Aug]
    └── data/       main+variables+outputs   # RDS Postgres + ElastiCache Redis (private) [REQUIREMENTS DONE 27-Aug]
```

**Refactor checklist (done items marked `[x]`):**

- [x] 2.1 Split flat resources into `modules/{vpc, security, compute}`
- [x] 2.2 Rename `vairable.tf` → `variables.tf`
- [x] 2.3 Move all values from `variables.tf` defaults → `terraform.tfvars`
- [x] 2.4 Fix `aws_eip` (was broken NAT ref) + rename `nat1`→`nat`
- [x] 2.5 Make 2 subnets **private** (`internal-elb` tag, no public IP)
- [x] 2.6 Restrict SSH:22 / SonarQube:9000 from `0.0.0.0/0` → tfvars CIDR _(placeholder to replace)_
- [x] 2.7 `terraform fmt -recursive` + `validate` — **valid ✅** (full `apply` still pending)
- [ ] 2.8a YOU+AWS console/CLI: create bucket `kpt-devvpc` (us-east-1) + enable versioning
- [ ] 2.8b YOU+AWS IAM: create user `terraform-dev`, attach IaaC/policies/terraform-dev.json, configure creds (`aws configure`)
- [ ] 2.8c TOGETHER: terraform init -migrate-state -> plan -> first apply
- [x] 2.9 Add EKS + IAM roles + ALB + RDS/ElastiCache — **coded 27-Aug** (`iam`, `eks`, `alb` modules ✓; `data` as requirements doc ready to implement). Apply still pending 2.8.

> ✅ **Terraform reorg gate:** config `validate`s with 0 errors ✅ (modules up through `eks` + `alb` wiring). Not applied because the S3 state bucket `kpt-devvpc` must be created first (2.8a).

### Stage 2 file map (original blueprint order, now equal to module split)

| #    | File                               | Purpose                                                                           |
| ---- | ---------------------------------- | --------------------------------------------------------------------------------- |
| 2.1  | `infra/variables.tf`               | CIDRs, names, AZs, instance types, AMI (values in tfvars)                         |
| 2.2  | `infra/backend.tf`                 | S3 remote-state + S3 lockfile (DynamoDB locking deprecated)                       |
| 2.3  | `infra/provider.tf`                | AWS provider region + default_tags                                                |
| 2.4  | `infra/modules/vpc/`               | VPC, 2 public + 2 private subnets, IGW, NAT, route tables (ELB/internal-elb tags) |
| 2.5  | `infra/modules/security/`          | runner SG, 22 + 9000 inbound restricted, egress all                               |
| 2.6  | `infra/modules/compute/`           | EC2 CI runner + keypair + AMI data-source                                         |
| 2.7  | `infra/eks.tf` (future)            | EKS control plane v1.30 + IAM role / OIDC (IRSA) + eAccess entries + nodegroup    |
| 2.8  | `infra/modules/alb.tf` (future)    | Internet-facing ALB → EKS ingress                                                 |
| 2.9  | `infra/modules/data.tf` (stateful) | RDS PostgreSQL Multi-AZ + ElastiCache Redis (private subnets) + S3 buckets        |
| 2.10 | `infra/outputs.tf`                 | Export runner IP, SonarQube URL, cluster IDs, DNS                                 |
| 2.11 | `infra/terraform.tfvars`           | Values/secrets — **gitignored**                                                   |

---

## Stage 3 — Kubernetes Deployment Manifests (P3)

> **NOTE (27-Aug):** structure was built directly under `K8s/` (flat, no `base/` sub-folder) and
> the DB tier uses **ExternalName Services pointing at RDS/ElastiCache** (not fallback statefulsets).
> The ALB is created dynamically via an `Ingress` + the in-cluster Load Balancer Controller.

- [x] 3.1 `K8s/namespace.yaml` — `robot-shop` namespace
- [x] 3.2 `K8s/postgres/*` + `K8s/redis/*` — ExternalName Services → RDS/ElastiCache + configmaps/secret
- [x] 3.2b `K8s/alb-controller/*` — in-cluster AWS Load Balancer Controller (SA + RBAC + Deployment, NO Helm)
- [x] 3.3 `K8s/backend/<svc>/*` — per service: deployment + service + configmap + hpa (**added 27-Aug**)
- [x] 3.4 `K8s/frontend/web-ui/*` + `K8s/ingress.yaml` — Web UI deployment + ALB ingress route (**added 27-Aug**)
- [x] 3.5 `K8s/helm/Chart.yaml` — Helm chart (**done 27-Aug**, lint PASS)
- [x] 3.6 `K8s/helm/values.yaml` — defaults + `values-dev.yaml` / `values-prod.yaml` per-env overrides (**done 27-Aug**)
- [x] 3.7 `K8s/helm/templates/*` — namespace / postgres / redis / backend loop / frontend / ingress templates (**done 27-Aug**; `helm template dev|prod` both render clean)

> ✅ **Stage 3 gate (pending apply):** `kubectl get pods -n robot-shop` → all services **Running/Ready**
> (probes passing); internal services reachable via ClusterIP; ingress provisions an ALB.
> Two deployment paths now exist for the same resources:
> **YAML-first** = `kubectl apply -Rf K8s/` ; **chart** = `helm upgrade --install robot-shop K8s/helm -f <env>.yaml`.

---

## Stage 4 — CI/CD Pipeline (P5)

> **Why we built the cloud manually first (instead of waiting for CI/CD):**
> The CI/CD pipeline's whole job is to test/build/push **application images** and
> (with GitOps, Stage 5) **deploy them**. But it can only do that *into an
> already-existing cluster*. There's a chicken-and-egg:
>
> - The EKS cluster / VPC / RDS / ALB must **exist before** the pipeline can
>   deploy anything into them (`kubectl`/ArgoCD need a live kubeconfig + a
>   namespace to target).
> - Provisioning infrastructure is a **one-time bootstrap** → done manually once,
>   verified by inspecting `terraform plan`/outputs. The pipeline is for the
>   **recurring app build/push/release loop**, not for the initial cloud bring-up.
> - So: **manual apply of Terraform (Stage 2) = turn on the lights**; **CI/CD
>   (Stage 4) = keep shipping app code**. One does not replace the other.
>
> Once infra is up, the pipeline automates the app side. (Terraform itself can be
> automated later via `gitlab-ci` terraform plan/apply — optional, noted at 4.3.)

- [ ] 4.1 `.gitlab-ci.yml` — 5 stages: compile/test → SonarQube gate → Trivy → Docker build → push (tag = `$CI_COMMIT_SHORT_SHA`, never `latest`)
- [ ] 4.2 `sonar-project.properties` — quality-gate config
- [ ] 4.3 (optional) Terraform stage — `terraform init-format` in CI + `plan` on MR / `apply` on merge (mirrors the manual 2.8 flow) — only after manual bootstrap works
- [ ] 4.4 Wire existing `common/gitlab-ci-build.yml` include + `common/image-tag.sh` tag policy into the pipeline

> ✅ **Stage 4 gate (pending):** pipeline runs **5 stages green**; immutable image tag pushed to Docker Hub / ECR; CI-built image tag is what Stage 3 manifests reference.

---

## Stage 5 — GitOps Continuous Delivery (P6)

- [ ] 5.1 `argocd/application.yaml` — CRD pointing at `K8s/helm/` → ArgoCD sync to `robot-shop`
- [ ] 5.2 `README` runbook update — handoff + hardening notes

> ✅ **Stage 5 gate (pending):** ArgoCD syncs from `K8s/helm/`; cluster drift auto-corrected; auto-prune kept **off** until stable.

---

## Guardrails to honor throughout

- [ ] Separate kubeconfig paths: `~/.kube/config-local` vs `~/.kube/config-aws`
- [x] S3 + server-side encryption + **S3 lockfile** (`use_lockfile = true`; DynamoDB deprecated) — _encoded in `backend.tf`_
- [ ] Deterministic image tags (`$CI_COMMIT_SHORT_SHA` / semantic) — never `latest`
- [ ] Explicit requests/limits + `livenessProbe` / `readinessProbe` on every pod
- [x] Least-privilege networking: restrict SSH (22) + SonarQube (9000) to authorized CIDRs _(placeholder CIDRs to replace)_
- [x] `prevent_destroy` + `ignore_changes` on the EC2 runner — _encoded in `compute` module_
