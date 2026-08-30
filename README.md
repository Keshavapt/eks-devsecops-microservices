# 🏗️ Three-Tier Architecture on AWS EKS — Terraform · CI/CD · GitOps

> **API Gateway–fronted 3-tier microservices platform** on **AWS EKS**, provisioned with **Terraform**, shipped through **GitLab CI** and **ArgoCD**.

This repository is the **team implementation workspace** for the complete AWS reference architecture:

| Doc                                            | What it is                                                                           |
| ---------------------------------------------- | ------------------------------------------------------------------------------------ |
| [`t-3-architecture2.md`](t-3-architecture2.md) | **Design blueprint** — full architecture, toolchain, repo layout, phases, guardrails |
| [`BUILD_PLAN.md`](BUILD_PLAN.md)               | **Living task checklist** — tick stages as they complete (6 stages + guardrails)     |
| [`SUBREADME.md`](SUBREADME.md)                 | **Consolidated sub-docs** — K8s apply guide + ALB-controller install + data-tier design |
| [`ARCHITECTURE.md`](ARCHITECTURE.md)           | Research/design notes (reference only)                                               |
| [`IaaC/`](IaaC/)                               | **Terraform** — root config + `modules/{vpc, security, compute, iam}`                |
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
- **Tier 2** — 5 microservices: `api-gateway`, `auth-service`, `product-service`, `payment-service`, `notification-service`
- **Tier 3** — Data: PostgreSQL (RDS) + Redis (ElastiCache)

---

## Repository structure

```
├── ARCHITECTURE.md        # research/design note
├── BUILD_PLAN.md          # task-tracking checklist (tick as you go)
├── t-3-architecture2.md   # full design blueprint
├── IaaC/                  # Terraform (current work — infra base, stage 2)
│   ├── main.tf            # composition root (thin)
│   ├── variables.tf       # inputs (values in tfvars)
│   ├── provider.tf        # aws provider
│   ├── backend.tf         # S3 remote state (partial config)
│   ├── data.tf            # artifacts bucket
│   ├── outputs.tf
│   ├── terraform.tfvars   # values (gitignored)
│   ├── environments/      # dev.backend.hcl / prod.backend.hcl
│   └── modules/{vpc, security, compute, iam, eks, alb, data}/
├── backend/               # 5 microservices (Stage 1, done)
│   ├── api-gateway/            # entry point, no DB
│   ├── auth-service/          # login/JWT → PostgreSQL
│   ├── product-service/       # catalog → PostgreSQL
│   ├── payment-service/       # orders/payments → PostgreSQL
│   └── notification-service/  # cart → Redis
├── frontend/
│   └── web-ui/            # thin nginx dashboard :8085
├── common/                # shared lib: image-tag.sh, gitlab-ci-build.yml
├── scripts/               # build-all.sh / gen-images-json.sh / test-all.sh
├── K8s/                   # deployment manifests (Stage 3, coded 27-Aug)
│   ├── namespace.yaml     # robot-shop namespace
│   ├── postgres/, redis/  # ExternalName Services → RDS / ElastiCache + config/secret
│   ├── backend/<svc>/     # per service: deployment + service (+hpa)
│   ├── frontend/web-ui/   # nginx dashboard deployment + service
│   ├── ingress.yaml       # ALB via in-cluster Load Balancer Controller
│   ├── alb-controller/    # LBC manifests (SA+RBAC+Deployment, no Helm)
│   └── helm/              # ⭐ Helm chart (Stage 3.5-3.7) — same resources,
│        │                 #    parameterised: values.yaml + values-{dev,prod}.yaml
│        └── templates/    # _helpers.tpl, namespace, postgres, redis, backend (loop),
│                         # frontend, ingress  → `helm template dev|prod` verified
└── .gitlab-ci.yml         # CI pipeline (Stage 4, work-in-progress)
```

> **Repo topology:** single repo now; each service folder **mirrors a future GitLab project**
> (backend/<svc> → `api-gateway`, `auth`, …) so we can split folder→project mechanically
> when per-service access control is needed. Each service is a **standalone Boot app** with its
> **own `pom.xml`** — the Maven parent aggregator was dropped (mirrors the future repo-per-service model).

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
| 1 · 5 app services | ✅ **done (24-Aug)** — 5 images built & health-verified (5/5 PASS on :1.0.0) |
| 2 · Infra + EKS    | **[~] in progress** — all 7 modules coded + validated ✓ (vpc/security/compute/iam/eks/alb/data); `terraform apply` pending (2.8 bootstrap) |
| 3 · K8s manifests  | **[~] coded (27-Aug)** — namespace, data tier (ExternalName→RDS/Redis), alb-controller, 5 backends, frontend, ingress **+ full Helm chart** (`K8s/helm/`, lint ✓); deploy gate pending cluster |
| 4 · CI/CD          | not started                                                           |
| 5 · ArgoCD         | not started                                                           |

---

## 🚀 Bootstrap commands — Stage 2.8 (first cloud bring-up)

> Bucket `kpt-devvpc` (us-east-1) already created ✅. Remaining: IAM user → init → plan → apply.

### Step 1 · Create the Terraform user (AWS CLI)

```bash
# 1a. create user
aws iam create-user --user-name terraform-dev

# 1b. attach least-privilege policy from this repo
aws iam put-user-policy --user-name terraform-dev \
  --policy-name terraform-dev-inline \
  --policy-document file://IaaC/policies/terraform-dev.json

# 1c. create access keys, then configure locally
aws iam create-access-key --user-name terraform-dev   # copy AccessKeyId / SecretAccessKey
aws configure    # paste keys; region = us-east-1

# verify identity
aws sts get-caller-identity
```

### Step 2 · Init remote state + first plan/apply (dev)

```bash
cd IaaC/
terraform init -backend-config=environments/dev.backend.hcl
terraform plan    -var-file=terraform.tfvars     # review EVERYTHING before applying
terraform apply   -var-file=terraform.tfvars     # ~15–20 min (EKS + RDS)
```

### Step 3 · Connect kubectl to the new cluster

```bash
aws eks update-kubeconfig --name <cluster_name> --region us-east-1 \
  --kubeconfig ~/.kube/config-aws        # guardrail: separate kubeconfig
kubectl get nodes                        # nodegroup Ready
```

### Step 4 · Deploy the app (either path)

```bash
# Path A — YAML-first:
kubectl apply -f K8s/namespace.yaml -Rf K8s/postgres -Rf K8s/redis -Rf K8s/backend -Rf K8s/frontend
# fill 01-service-account.yaml role-arn: terraform output -raw lb_controller_role_arn
kubectl apply -Rf K8s/alb-controller && kubectl apply -f K8s/ingress.yaml

# Path B — Helm chart:
helm upgrade --install robot-shop K8s/helm -n robot-shop \
  --create-namespace -f K8s/helm/values-dev.yaml \
  --set images.tag=<CI_COMMIT_SHORT_SHA>
```

### Step 5 · Fill the DB placeholders with real endpoints

```bash
terraform output rds_endpoint redis_endpoint   # → paste into ConfigMaps / values-dev.yaml
```

---

## Stage 1 — verify locally (done)

Docker-compose was dropped in favor of **VERSION-tagged images** + a local test gate:

```
./scripts/build-all.sh   # build 5 backend + web-ui images, tagged from VERSION (→ :1.0.0)
./scripts/test-all.sh    # run all 5 → expect 5/5 health checks PASS
```

---

> ⚠️ **Secrets:** all `*.pem`, `*.key`, `.env` are gitignored — never commit keys/credentials.
