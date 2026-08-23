# 🚀 Comprehensive Project Guide: AWS EKS, Terraform, CI/CD & GitOps

> **Team Implementation Blueprint — Complete Reference** · **Standalone / Greenfield**
>
> **Flow:** AWS Infrastructure (Terraform) ➔ CI & Code Quality (GitLab CI / Docker / SonarQube / Trivy) ➔ Container Orchestration (AWS EKS & Helm) ➔ GitOps Continuous Delivery (ArgoCD)
>
> **Scope note:** This document is **self-contained** and not tied to any existing repository or codebase in the project folder. The project is **not yet started**; existing Terraform/`IaaC`/`EKS_project` files are out of scope here and will be refactored separately to match this blueprint once the design is agreed.

---

## 📑 Table of Contents

1. [System Architecture Blueprint](#1-system-architecture-blueprint)
2. [Technology Stack & Toolchain](#2-technology-stack--toolchain)
3. [Repository Structure](#3-repository-structure)
4. [Infrastructure Layer Breakdown](#4-infrastructure-layer-breakdown)
5. [Application Tiers & Services](#5-application-tiers--services)
6. [End-to-End Lifecycle Flow](#6-end-to-end-infrastructure-lifecycle-flow)
7. [Implementation Phases (Team Tasks)](#7-implementation-phases-team-tasks)
8. [Best Practices & Guardrails](#8-best-practices--guardrails)
9. [Prerequisites & Setup Checklist](#9-prerequisites--setup-checklist)
10. [References](#10-references)

---

## 1. System Architecture Blueprint

The diagram below shows the end-to-end flow across the four pillars: **developer workstation → Terraform IaC + Git push → AWS VPC / EKS → CI pipeline → registry → ArgoCD GitOps → live cluster**.

```text
+----------------------------------------------------------------------------------------------------+
|                                    DEVELOPER WORKSTATION (macOS)                                   |
|    • Git SCM (Code Push)   • Terraform CLI (IaC)   • kubectl / Helm (K8s)   • AWS CLI (IAM Auth)   |
+----------------------------------------------------------------------------------------------------+
                                                  │
                 ┌────────────────────────────────┴────────────────────────────────┐
                 ▼ (Terraform IaC Apply)                                           ▼ (Git Push Webhook)
+─────────────────────────────────────────────────────────+      +───────────────────────────────────+
| AWS VPC (10.0.0.0/16)                                   |      | GIT REPOSITORY (GitLab / GitHub)  |
|                                                         |      | (.gitlab-ci.yml Pipeline)         |
|  +───────────────────────────────────────────────────+  |      +───────────────────────────────────+
|  | PUBLIC SUBNET (10.0.101.0/24)                     |  |                        │
|  |  • EC2 Instance (t2.medium)                       |  |                        ▼
|  |     - GitLab Runner (Docker Executor)             |  |      +───────────────────────────────────+
|  |     - SonarQube Server (Port 9000)                |  |◄─────| TRIGGER RUNNER STAGES             |
|  |     - Trivy Security Scanner                      |  |      | 1. Maven Compile & Unit Tests     |
|  +───────────────────────────────────────────────────+  |      | 2. SonarQube Quality Gate Check   |
|                           │                             |      | 3. Trivy Vulnerability Scan       |
|                           ▼ Docker Build & Push         |      | 4. Docker Build & Push to Hub/ECR |
|  +───────────────────────────────────────────────────+  |      +───────────────────────────────────+
|  | CONTAINER REGISTRY (Docker Hub / AWS ECR)         |  |                        │
|  +───────────────────────────────────────────────────+  |                        │ Pushes Image Tag ($CI_COMMIT_SHORT_SHA)
|                           │                             |                        ▼
|  +────────────────────────┴──────────────────────────+  |      +───────────────────────────────────+
|  | PRIVATE SUBNETS (10.0.1.0/24 & 10.0.2.0/24)       |  |      | DOCKER HUB / AWS ECR              |
|  | AWS EKS MANAGED CLUSTER (v1.30)                   |  |      | (myapp:3a7f1b2)                   |
|  |                                                   |  |      +───────────────────────────────────+
|  |  +─────────────────────────────────────────────+  |  |                        │
|  |  | EKS CONTROL PLANE (Managed API Server)      |  |  |                        │ Pulls Helm Charts & App Spec
|  |  |  • EKS Access Entries API (RBAC)            |  |  |                        ▼
|  |  |  • OIDC Identity Provider (IRSA)            |  |  |      +───────────────────────────────────+
|  |  +─────────────────────────────────────────────+  |  |      | ARGOCD GITOPS CONTROLLER          |
|  |                         │                         |  |      | (Reconciles K8s/helm to Cluster)  |
|  |  +──────────────────────┴──────────────────────+  |  |      +───────────────────────────────────+
|  |  | MANAGED NODE GROUP (Compute Workers)        |  |  |                        │
|  |  |  • Ingress / AWS Load Balancer Controller   |  |  |                        ▼
|  |  |  • Tier 1: Frontend Web UI (Pods & Svcs)    |  |  |      +───────────────────────────────────+
|  |  |  • Tier 2: Microservices Backend & HPA      |  |  |      | LIVE EKS THREE-TIER RUNNING       |
|  |  |  • Tier 3: In-Cluster DBs (Mongo/Redis)     |  |  |      +───────────────────────────────────+
|  |  +─────────────────────────────────────────────+  |  |
|  +───────────────────────────────────────────────────+  |
+─────────────────────────────────────────────────────────+
```

## 2. Technology Stack & Toolchain

| Area | Tool | Version / Pin | Notes |
|------|------|---------------|-------|
| IaC | Terraform | ≥ 1.5.0 · AWS provider `~> 5.0` | VPC, EC2, EKS, S3, DynamoDB |
| VCS / CI | GitLab (or GitHub) | Latest | `.gitlab-ci.yml` pipeline definition |
| Container build | Docker | Latest | Build & push runner images |
| Code quality | SonarQube | Latest · port 9000 | Quality-gate gatekeeper in CI |
| Security scan | Trivy | Latest | Filesystem + image CVE scanning |
| Orchestration | Kubernetes (EKS) | **v1.30** (managed) | Control plane + managed node groups |
| Packaging | Helm | v3 | Chart-based app deployment |
| Cloud | AWS | us-east-1 | Region used throughout this blueprint |
| GitOps | ArgoCD | Latest | Declarative sync + self-healing |
| Access | kubectl / AWS CLI v2 | Match cluster version | `kubectl` must be ≤ cluster version |

**Configuration summary (used by Terraform `main.tf` / `terraform.tfvars`):**

| Parameter | Value |
|-----------|-------|
| Region | `us-east-1` |
| VPC CIDR | `10.0.0.0/16` |
| Public subnets | `10.0.101.0/24`, `10.0.102.0/24` |
| Private subnets | `10.0.1.0/24`, `10.0.2.0/24` |
| EKS version | `1.30` |
| Node instance type | `t3.medium` (min 2 · max 4 · desired 2) |
| Runner instance | `t2.medium`, Ubuntu 22.04, 30 GB gp3 |
| Container tag | `$CI_COMMIT_SHORT_SHA` (never `latest`) |

---

## 3. Repository Structure

This is the **single source of truth** for the repository layout. Every folder maps to one pipeline step, so any team member can pick up a folder and implement it independently.

```text
three-tier-architecture-demo_1/
├── terraform/                       # Step 1: AWS Infrastructure as Code
│   ├── main.tf                      # Providers, VPC, EKS, and EC2 Runner
│   ├── variables.tf                 # Configurable variables
│   ├── outputs.tf                   # Computed endpoints, IPs, and IDs
│   ├── terraform.tfvars             # Custom values / parameters
│   └── backend.tf                   # S3 + DynamoDB remote-state backend (recommended)
│
├── K8s/                             # Step 2 & 3: Kubernetes Deployment Manifests
│   ├── base/                        # Raw declarative K8s manifests
│   │   ├── 00-namespace.yaml        # Namespace definition (robot-shop)
│   │   ├── 01-database/             # MongoDB, MySQL, Redis
│   │   ├── 02-backend/              # Microservices (Cart, User, Payment)
│   │   └── 03-frontend/             # Web UI & Ingress
│   └── helm/                        # Helm chart template for EKS
│       ├── Chart.yaml
│       ├── values.yaml
│       └── templates/
│
├── .gitlab-ci.yml                   # Step 4: GitLab CI Pipeline definition
├── argocd/                          # Step 5: ArgoCD GitOps Sync CRD
│   └── application.yaml
├── src/                             # Microservice application source code
│   └── ...                          # Java/Spring Boot & frontend source files
└── README.md                        # Project overview & team runbook
```

**Folder → pipeline mapping (who does what):**

| Repo folder | Pipeline step | Primary deliverable |
|-------------|---------------|---------------------|
| `terraform/` | 1. Provision AWS | VPC, subnets, IGW/NAT, EC2 runner, EKS cluster, node groups |
| `K8s/base/` | 2. Raw manifests | Namespaces, DBs, backend, frontend, Ingress |
| `K8s/helm/` | 3. Helm packaging | Reusable chart consuming `values.yaml` per environment |
| `.gitlab-ci.yml` | 4. CI/CD | Compile → test → Sonar → Trivy → Docker push |
| `argocd/` | 5. GitOps | `application.yaml` CRD pointing at `K8s/helm/` |

## 4. Infrastructure Layer Breakdown

### 4.1 Layer 1 — Networking & Core VPC (AWS)

- **VPC CIDR:** `10.0.0.0/16`, DNS support + DNS hostnames enabled — a dedicated, isolated software-defined network.

**Public Subnets (`10.0.101.0/24`, `10.0.102.0/24`)**
- Attached to the **Internet Gateway (IGW)** for inbound user traffic and outbound routing.
- Host the **public-facing Application Load Balancer (ALB)** and the **EC2 CI Runner** instance.
- Tagged `"kubernetes.io/role/elb" = "1"` for dynamic AWS Load Balancer Controller provisioning.

**Private Subnets (`10.0.1.0/24`, `10.0.2.0/24`)**
- Outbound internet access handled strictly via a **managed NAT Gateway**.
- Host all EKS managed worker nodes, internal microservice pods, and data storage instances.
- Tagged `"kubernetes.io/role/internal-elb" = "1"` for internal microservice routing.

> 💡 Keep the subnet layout symmetric — **2 public + 2 private**, one of each per AZ (`us-east-1a`, `us-east-1b`).

### 4.2 Layer 2 — Compute & CI/CD Security Infrastructure

**EC2 Self-Hosted Runner Instance**
- **Sizing:** `t2.medium` (2 vCPU, 4 GB RAM) · **OS:** Ubuntu 22.04 LTS · **Disk:** 30 GB `gp3`.
- **AMI:** Ubuntu 22.04 LTS (HVM, 64-bit — e.g., `*-ubuntu-jammy-22.04-*` family). Keep the AMI as a variable/`tfvars` input so it is easy to swap.
- **Role:** dedicated execution plane running **Docker Engine**, **GitLab Runner Agent**, and **SonarQube Server**.
- **Outputs:** `ci_runner_public_ip`, `sonarqube_url` = `http://<public-ip>:9000`.

**Security Group Rules (EC2 Runner)**

| Direction | Port(s) | Protocol | Source / Destination | Purpose |
|-----------|---------|----------|----------------------|---------|
| Inbound | 22 | TCP | Developer workstation IP *(least privilege)* | SSH administration |
| Inbound | 9000 | TCP | Team CIDR | SonarQube Web UI + quality-gate reporting |
| Outbound | All | All (`-1`) | `0.0.0.0/0` | Reach Git, Docker Hub, and AWS API endpoints |

> ⚠️ **Guardrail:** never open SSH (22) or SonarQube (9000) to `0.0.0.0/0`; restrict to authorized IPs/CIDRs only.

### 4.3 Layer 3 — Container Orchestration & Cluster Architecture (Amazon EKS)

- **Control Plane:** AWS-managed Kubernetes API Server **v1.30** with public endpoint access and IAM OIDC authentication.
- **Worker Node Group:**
  - Amazon Linux 2 / Ubuntu managed nodes across **`us-east-1a`** and **`us-east-1b`**.
  - Autoscaling: **min 2 · max 4 · desired 2** × **`t3.medium`**.
- **Authentication & RBAC (modern defaults):**
  - **EKS Access Entries API** for IAM user/role → cluster permission mapping.
  - **OIDC identity provider** enabled for **IAM Roles for Service Accounts (IRSA)**.
- **In-cluster add-ons:** CoreDNS, kube-proxy, VPC CNI, **AWS Load Balancer Controller**.

### 4.4 Layer 4 — Application Tiers & Data Layer

| Tier | Name | Deployment | Components |
|------|------|------------|------------|
| Tier 1 | Presentation (Web / Ingress) | Pods + ClusterIP Svc + ALB Ingress | Frontend Web UI |
| Tier 2 | Application (Microservices) | Deployments + HPA | User, Cart, Catalog, Orders, Payment, … |
| Tier 3 | Data & Caching | StatefulSets (dev) / AWS managed (prod) | **Dev:** MongoDB, Redis, MySQL on EBS CSI · **Prod:** RDS PostgreSQL (Multi-AZ) + ElastiCache Redis |

- **Tier 1 — Presentation:** Web UI frontend pods exposed via `ClusterIP` services and AWS Load Balancer Controller (ALB Ingress).
- **Tier 2 — Application:** decoupled backend microservices; **Horizontal Pod Autoscaler (HPA)** driven by CPU / memory utilization.
- **Tier 3 — Data & Caching:**
  - *Development / budget setup:* in-cluster stateful pods (MongoDB, Redis, MySQL) backed by **EBS CSI** storage volumes.
  - *Production target:* fully managed **Amazon RDS PostgreSQL (Multi-AZ)** and **Amazon ElastiCache Redis** provisioned in private subnets.

### 4.5 Layer 5 — GitOps & Continuous Delivery (ArgoCD)

- **ArgoCD Server & Controller** installed inside the dedicated `argocd` cluster namespace.
- **GitOps reconciliation loop:** monitors the Git configuration repository path **`K8s/helm/`** and automatically synchronizes Helm releases to the target namespace **`robot-shop`**.
- **Self-healing & pruning:** automated drift correction ensures live cluster state always matches declarative Git definitions.

---

## 5. Application Tiers & Services

The blueprint follows the **e-commerce reference layout**: **8 microservices + 2 databases** running behind one gateway.

| # | Service | Responsibility | Backing store |
|---|---------|----------------|---------------|
| 1 | `api-gateway` | Single entry point: auth, rate limiting, routing | — |
| 2 | `user-service` | Customers, signup/login, JWT | PostgreSQL |
| 3 | `catalog-service` | Products, inventory catalog | PostgreSQL |
| 4 | `cart-service` | Shopping-cart state | Redis |
| 5 | `order-service` | Orders & payment flows | PostgreSQL |
| 6 | `payment-service` | Payments, refunds | PostgreSQL |
| 7 | `notification-service` | Emails, SMS (SNS/SES) | S3 / queue |
| 8 | `inventory-service` | Stock updates | Redis + PostgreSQL |

**Kubernetes objects to ship per service:**
- `Deployment` + `Service (ClusterIP)` — internal-only access
- `ConfigMap` / `Secret` — environment config + DB credentials
- `HorizontalPodAutoscaler` — scale on CPU/memory
- `PodDisruptionBudget` — safe rolling updates
- Namespace isolation — `dev / staging / prod` (blueprint target: `robot-shop`)

---

## 6. End-to-End Infrastructure Lifecycle Flow

### Phase 1 — Infrastructure Provisioning (Terraform)

1. Terraform applies **VPC, Subnets, NAT Gateways, and Security Groups**.
2. Terraform provisions the **Amazon EKS Control Plane & Worker Node Groups**.
3. Terraform creates the **EC2 instance** for the CI Runner & SonarQube.

### Phase 2 — Tooling Initialization & Runner Registration

1. SSH into the EC2 Runner → initialize **Docker**, **SonarQube** (port 9000), and **Trivy**.
2. Register the **GitLab Runner** with the Docker executor pointing at pre-built build environments.

### Phase 3 — Continuous Integration Pipeline (Code Push ➔ Registry)

1. Developer pushes a commit to the Git repository.
2. Runner executes **Maven compile, unit testing, and SonarQube static analysis**.
3. **Trivy** scans the filesystem and base container dependencies for CVEs.
4. **Docker** builds the container artifact tagged with `$CI_COMMIT_SHORT_SHA` and pushes it to the Registry (Docker Hub / ECR).

### Phase 4 — Continuous Delivery & Live Deployment (GitOps / ArgoCD)

1. ArgoCD detects new Git revisions or updated Helm chart values.
2. ArgoCD executes a **dry-run diff** against the live EKS cluster state.
3. Manifests are applied to EKS — **pods roll out with rolling updates behind the ALB Ingress**.

---

## 7. Implementation Phases (Team Tasks)

Break the build into small, reviewable work packages so the group can parallelize:

| Phase | Deliverable | Team focus | Refs |
|-------|-------------|-----------|------|
| **P0** | Local microservices + Docker Compose (8 services, 2 DBs) | `src/` owners | Video 1 concepts |
| **P1** | Terraform: VPC + subnets + IGW/NAT + EC2 runner | `terraform/` | Video 2 network |
| **P2** | Terraform: EKS cluster + managed node groups + RBAC | `terraform/` | Video 1 |
| **P3** | Deploy microservices: manifests + ingress / API gateway | `K8s/base/`, `K8s/helm/` | Video 1 |
| **P4** | Terraform: RDS + ElastiCache in private subnets | `terraform/` | Video 2 |
| **P5** | CI/CD pipeline + autoscaling (HPA + node groups) | `.gitlab-ci.yml` | both |
| **P6** | Observability + GitOps (ArgoCD) hardening | `argocd/` | bonus |

**Definition of Done checklist:**

- [ ] `terraform apply` completes with **0 errors** and outputs (`sonarqube_url`, `ci_runner_public_ip`) are reachable.
- [ ] CI pipeline runs **5 stages green** (compile/test → SonarQube gate → Trivy → Docker build → push).
- [ ] Image tag is immutable (`$CI_COMMIT_SHORT_SHA`), never `latest`.
- [ ] `kubectl get pods -n robot-shop` shows all services **Running/Ready** (readiness probes passing).
- [ ] ALB Ingress routes traffic to the frontend; internal services reachable via ClusterIP.
- [ ] ArgoCD syncs from `K8s/helm/`; auto-prune kept **off** until the cluster is stable.

---

## 8. Key Infrastructure Best Practices & Guardrails

| Guardrail | Rule | Why it matters |
|-----------|------|----------------|
| **Kubeconfig separation** | Isolate `~/.kube/config-local` vs `~/.kube/config-aws` | Prevents accidental cluster modifications |
| **Remote state management** | S3 bucket + server-side encryption + DynamoDB state locking | Avoids state corruption during multi-user Terraform runs |
| **Deterministic deployment identifiers** | Never `:latest`; use `$CI_COMMIT_SHORT_SHA` or semantic versions | Safe, reproducible rollbacks via ArgoCD |
| **Resource quotas & probes** | Explicit `requests`/`limits` + `livenessProbe`/`readinessProbe` on every pod | Prevents worker-node memory starvation |
| **Least-privilege networking** | Restrict SSH (22) and SonarQube (9000) to authorized IPs | Never expose management ports to `0.0.0.0/0` |

> **Bonus guardrail:** enable **`prevent_destroy`** on the EC2 runner and use `ignore_changes` for `ami`/`user_data`/`key_name` so CI history is not wiped on recreation.

---

## 9. Prerequisites & Setup Checklist

### 9.1 Account & Access

- [ ] AWS account with an **IAM user** (programmatic + console) and permissions: EC2, VPC, EKS, IAM, S3, DynamoDB, CloudWatch.
- [ ] AWS CLI v2 configured (`aws configure`) with the correct region `us-east-1`.
- [ ] SSH key pair (`<your-key-pair>.pem`) created in the target region and stored locally with `chmod 600`.

### 9.2 Local Toolchain (developer workstation)

| Tool | Version | Verify |
|------|---------|--------|
| Terraform | ≥ 1.5.0 | `terraform version` |
| AWS CLI | v2 | `aws --version` |
| kubectl | 1.30.x | `kubectl version --client` |
| Helm | v3 | `helm version` |
| Docker | latest | `docker version` |
| Git | latest | `git --version` |

### 9.3 Cluster & GitOps access

- [ ] `aws eks update-kubeconfig --name <cluster> --region us-east-1` to generate `kubeconfig`.
- [ ] Keep local vs AWS kubeconfig paths **separate** (Guardrail #1).
- [ ] Install ArgoCD: `kubectl create namespace argocd && kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml`.
- [ ] Register the GitLab Runner (Docker executor) on the EC2 instance before enabling CI.

### 9.4 Remote state (one-time)

- [ ] Create S3 bucket (server-side encryption) + DynamoDB table (`LockID` primary key) for Terraform locking.
- [ ] Point `backend "s3"` at the bucket and enable `dynamodb_table` in `provider.tf`/`backend.tf`.

---

## 10. References

| Reference | Source |
|-----------|--------|
| **Video 1** — E-Commerce Three-Tier on AWS EKS (8 services, 2 DBs) | [https://youtu.be/8T0UnSgywzY](https://youtu.be/8T0UnSgywzY) |
| **Video 2** — AWS Three-Tier Deployment: VPC, Subnets, ALB, ASG, RDS | [https://youtu.be/yeyr6OBMfcE](https://youtu.be/yeyr6OBMfcE) |
| AWS EKS user guide | [https://docs.aws.amazon.com/eks/](https://docs.aws.amazon.com/eks/) |
| Terraform AWS provider | [https://registry.terraform.io/providers/hashicorp/aws/latest](https://registry.terraform.io/providers/hashicorp/aws/latest) |
| ArgoCD documentation | [https://argo-cd.readthedocs.io/](https://argo-cd.readthedocs.io/) |

**One-sentence summary:** *A public ALB + API gateway routes HTTPS traffic to containerized microservices on an EKS cluster (Tier 1→2), which persist to RDS PostgreSQL and ElastiCache Redis in private subnets (Tier 3) — everything provisioned by Terraform and shipped through a CI/CD + GitOps pipeline.*
