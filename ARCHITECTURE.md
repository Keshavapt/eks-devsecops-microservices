# 3-Tier Microservices Architecture — API Gateway Platform
> **Project Building Reference · AWS + Terraform + Kubernetes (EKS)**

---

## 1. Project Overview

This project builds a **3-tier microservices application** fronted by an
**API Gateway**, deployed on **AWS** using **Terraform** (Infrastructure as
Code) and **Kubernetes (Amazon EKS)** for container orchestration.

The design merges the two reference videos:

| Reference Video | What we take from it |
|-----------------|----------------------|
| **[Video 1 — E-Commerce Three-Tier on AWS EKS](https://youtu.be/8T0UnSgywzY?si=vbwGJDWQtw-QPunP)** | 8 microservices + 2 databases deployed on EKS, Ingress/API Gateway routing, namespace/service layout |
| **[Video 2 — AWS Three-Tier Deployment](https://youtu.be/yeyr6OBMfcE?si=ObZTh2q118EBn8al)** | Classic 3-tier IaC: VPC, Public/Private subnets, ALB, Auto Scaling Groups, RDS |

---

## 2. Application Type — “API Gateway for Microservices”

A **microservice platform behind an API Gateway** is the ideal capstone for a
DevOps interview project because a single repo demonstrates every expected
concept on one architecture.

**Why this choice:**

- Naturally maps to a **3-tier** split (Edge / Application / Data).
- API Gateway centralizes **auth, rate limiting, routing, observability**.
- Microservices exercise **Kubernetes** (Deployments, Services, HPA, ConfigMaps).
- Terraform covers the full **AWS** footprint (network → cluster → RDS).
- Every **DevOps** major tech plugs into the same pipeline.

**Proposed domain (e-commerce, matching Video 1):**

```
┌────────────────────────────────────────────────────────────────────┐
│                           CLIENTS                                  │
│                    (Web / Mobile / Postman)                        │
└───────────────────────────────┬────────────────────────────────────┘
                                │ HTTPS
                                ▼
┌────────────────────────────────────────────────────────────────────┐
│ TIER 1  EDGE / PRESENTATION                                        │
│   AWS ALB (public) ──► AWS API Gateway OR Kong/Nginx Ingress       │
│   └─ Auth (JWT/OIDC) · Rate limiting · Route /api/*                │
└───────────────────────────────┬────────────────────────────────────┘
                                │ internal route
                                ▼
┌────────────────────────────────────────────────────────────────────┐
│ TIER 2  APPLICATION  (Amazon EKS — Kubernetes cluster)             │
│   ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐          │
│   │ Users    │  │ Catalog  │  │ Cart     │  │ Orders   │ ... 8    │
│   │ Service  │  │ Service  │  │ Service  │  │ Service  │  services│
│   └────┬─────┘  └────┬─────┘  └──────────┘  └────┬─────┘          │
│        │             │                           │                │
│   ┌────▼─────────────▼───────────────────────────▼─────┐          │
│   │ HPA · ConfigMaps/Secrets · Service Mesh (optional) │          │
│   └────────────────────────────────────────────────────┘          │
└───────────────────────────────┬────────────────────────────────────┘
                                │ private connections
                                ▼
┌────────────────────────────────────────────────────────────────────┐
│ TIER 3  DATA                                                       │
│   RDS PostgreSQL (primary DB)     ElastiCache Redis (cache)        │
│   S3 (static assets / backups)    └─ 2 databases per Video 1       │
└────────────────────────────────────────────────────────────────────┘

```

---

## 3. Tier 1 — Edge / Presentation (Web + API Gateway)

Incoming traffic enters **one public entry point**, as in Video 2’s ALB.

| Component | AWS / K8s Resource | Purpose |
|-----------|--------------------|---------|
| Load Balancer | AWS **ALB** (internet-facing) | TLS termination, front door |
| API Gateway | **Kong / Nginx Ingress Controller** on EKS (or AWS API Gateway) | Route `/api/*` to correct microservice |
| Auth filter | OIDC / JWT sidecar or Kong plugin | Validate tokens before routing |
| Rate limiting | Kong plugin / ingress annotation | Throttle per-client |

**Traffic flow (Tier 1):**
`Client ─► Internet ALB ─► (TLS) ─► API Gateway ─► JWT check ─► route to Tier 2`

---

## 4. Tier 2 — Application (Microservices on EKS)

8 microservices (Video 1 style) packaged as Docker containers, deployed on
**Amazon EKS** (managed Kubernetes). Video 2’s **Auto Scaling** maps to
Kubernetes **HPA** (Horizontal Pod Autoscaler).

| # | Microservice | Responsibility | Backing store |
|---|--------------|----------------|---------------|
| 1 | `api-gateway` | Single entry, auth, routing | — |
| 2 | `auth-service` | Customers, signup/login, JWT | PostgreSQL |
| 3 | `product-service` | Products, inventory | PostgreSQL |
| 4 | `notification-service` | Shopping cart state | Redis |
| 5 | `payment-service` | Orders, payment flows | PostgreSQL |
| 6 | `payment-service` | Payments, refunds | PostgreSQL |
| 7 | `notification-service` | Emails, SMS (SNS/SES) | S3 / queue |
| 8 | `inventory-service` | Stock updates (Video 1) | Redis + PostgreSQL |

**Kubernetes objects per service:**
- `Deployment` + `Service (ClusterIP)` — internal only
- `ConfigMap` / `Secret` — environment + DB credentials
- `HPA` — autoscale on CPU/memory (Video 2 Auto Scaling equivalent)
- `PodDisruptionBudget` — safe rolling updates
- Namespace isolation: `dev`, `staging`, `prod`

**Service-to-service communication:** Kubernetes DNS (`svc.cluster.local`)
or a service mesh (Istio/external-dns) — optional stretch goal.
---

## 5. Tier 3 — Data

2 databases as in Video 1, provisioned via Terraform in **private subnets**
(Video 2), reachable only from inside the VPC / EKS.

| Store | Service | Notes |
|-------|---------|-------|
| **RDS PostgreSQL** | Orders, users, catalog, payments | Multi-AZ, backups, no public access |
| **ElastiCache Redis** | Cart, cache, session | TTL cache on hot reads |
| **S3** | Product images, backups, logs | Static assets + artifacts |

> Fallback option: run PostgreSQL/Redis as **StatefulSets on EKS** to keep the
> whole stack inside Kubernetes — but **RDS/ElastiCache is the production
> best practice** and shows AWS depth.

---

## 6. Terraform — Infrastructure as Code (Video 2 layout)

One Terraform repo provisions the **entire AWS footprint** in layers so you
can `apply` them in order.

```
terraform/
├── 00-provider/
│   ├── main.tf            # aws provider, backend (S3 + DynamoDB lock)
│   └── backend.tf
├── 01-network/
│   ├── main.tf            # VPC (10.0.0.0/16)
│   ├── subnets.tf         # 2 public  + 4 private  (across 2 AZs)
│   ├── igw.tf             # Internet Gateway
│   ├── nat.tf             # NAT Gateways for private subnets
│   └── routing.tf         # route tables + associations
├── 02-security/
│   ├── security-groups.tf # ALB, EKS nodes, RDS
│   └── iam.tf             # EKS cluster/node roles, IRSA
├── 03-eks/
│   ├── cluster.tf         # EKS control plane
│   ├── nodegroups.tf      # managed node groups (ASG equivalent)
│   └── addons.tf          # CoreDNS, kube-proxy, CNI, ALB controller
├── 04-data/
│   ├── rds.tf             # PostgreSQL Multi-AZ, private subnets
│   ├── redis.tf           # ElastiCache Redis
│   └── s3.tf              # buckets
└── 05-alb/
    └── alb.tf             # internet-facing ALB → targets EKS ingress
```

**Video 2 mappings kept deliberately:**
- `VPC + public/private subnets` → `01-network`
- `ALB` → `05-alb`
- `Auto Scaling Groups` → EKS **managed node groups** + HPA
- `RDS` → `04-data/rds.tf`

---

## 7. Kubernetes Manifests — minimal repo layout

```
k8s/
├── namespaces/
│   └── prod.yaml
├── api-gateway/
│   ├── deployment.yaml
│   ├── service.yaml
│   └── ingress.yaml          # exposed via ALB ingress controller
├── services/
│   ├── auth-service/
│   │   ├── deployment.yaml
│   │   ├── service.yaml
│   │   ├── hpa.yaml
│   │   ├── configmap.yaml
│   │   └── secret.yaml
│   └── … (catalog, cart, order, payment, notification, inventory)
└── databases/                # optional: in-cluster dev fallback
    ├── postgres-statefulset.yaml
    └── redis-statefulset.yaml
```
---

## 8. DevOps CI/CD Pipeline

Full lifecycle automation = the “DevOps major tech” story.

```
Git push ─► GitHub Actions / GitLab CI
              ├─ Stage 1  Lint + Unit tests        (service code)
              ├─ Stage 2  Build + push Docker images (ECR)
              ├─ Stage 3  Terraform plan/apply     (infra changes)
              ├─ Stage 4  kubeconfig set-context    (eksctl/aws cli)
              ├─ Stage 5  kubectl apply -f k8s/     (rolling deploy)
              └─ Stage 6  smoke tests + ArgoCD sync  (GitOps optional)
```

| Area | Tools |
|------|-------|
| SCM | GitHub / GitLab |
| CI/CD | GitHub Actions, ArgoCD (GitOps) |
| IaC | Terraform (plan/apply), Terragrunt (optional) |
| Containers | Docker, Docker Compose (local dev) |
| Orchestration | Kubernetes — EKS, kubectl, Kustomize/Helm |
| Observability | Prometheus + Grafana, CloudWatch, EFK/Loki |
| Security | AWS Secrets Manager, IAM/IRSA, RBAC, scanning (Trivy) |

---

## 9. Suggested Implementation Phases (build order)

| Phase | Deliverable | Refs |
|-------|-------------|------|
| **P0** | Local microservices + Docker Compose (8 services, 2 DBs) | Video 1 concepts |
| **P1** | Terraform: VPC + subnets + IGW/NAT (Video 2 network) | Video 2 |
| **P2** | Terraform: EKS cluster + managed node groups | Video 1 |
| **P3** | Deploy microservices — manifests + ingress/API Gateway | Video 1 |
| **P4** | Terraform: RDS + ElastiCache in private subnets | Video 2 |
| **P5** | CI/CD pipeline + autoscaling (HPA + node groups) | both |
| **P6** | Observability + GitOps (ArgoCD) hardening | bonus |

---

## 10. Quick References

- Video 1: [Deploy an E-Commerce Three Tier application on AWS EKS | 8 Services and 2 Databases](https://youtu.be/8T0UnSgywzY?si=vbwGJDWQtw-QPunP)
- Video 2: [AWS Three-Tier Architecture Deployment Step-by-Step | VPC, Subnets, ALB, Auto Scaling, RDS](https://youtu.be/yeyr6OBMfcE?si=ObZTh2q118EBn8al)

**One-sentence summary:** *A public ALB + API Gateway routes HTTPS traffic to 8
containerized microservices on an EKS cluster (Tier 1→2), which persist to RDS
PostgreSQL and ElastiCache Redis in private subnets (Tier 3) — everything
provisioned by Terraform and shipped through a CI/CD pipeline.*