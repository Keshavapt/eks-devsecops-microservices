# 📚 Consolidated Sub-Docs — K8s Manifests · ALB Controller · Data Tier

> **This single file replaces** these former per-folder docs (moved to repo root):
> ~~`K8s/README.md`~~ · ~~`K8s/alb-controller/README.md`~~ · ~~`K8s/data/requirements.md`~~
> Pair with [`BUILD_PLAN.md`](BUILD_PLAN.md) (progress) and the main [`README.md`](README.md) (overview).

---

## 📑 Part 1 — Stage 3 Kubernetes Manifests (the old `K8s/README.md`)

Plain YAML, one concern per file. Deployed with `kubectl` after the cluster is up
(Stage 2 apply) and the ALB controller is installed.

### Layout

```
K8s/
├── namespace.yaml                  # robot-shop namespace (apply FIRST)
├── postgres/  (configmap, secret, service ExternalName -> RDS)
├── redis/     (configmap, service ExternalName -> ElastiCache)
├── backend/
│   ├── api-gateway/        deployment · service · hpa
│   ├── auth-service/       deployment · service (reads postgres-config/secret)
│   ├── product-service/    deployment · service (reads postgres-config/secret)
│   ├── payment-service/    deployment · service (reads postgres-config/secret)
│   └── notification-service/deployment·service (reads redis-config)
├── frontend/web-ui/         deployment · service (nginx :8085)
├── alb-controller/          in-cluster AWS LB Controller (SA+RBAC+Deploy, no Helm)
├── helm/                    ⭐ Helm chart packaging the SAME resources
└── ingress.yaml             creates the AWS ALB via the LBC (path-based routing)
```

### Apply order

```bash
# 0. Namespace first
kubectl apply -f K8s/namespace.yaml

# 1. Data-layer config (needs real RDS/ElastiCache endpoints first)
kubectl apply -f K8s/postgres/
kubectl apply -f K8s/redis/

# 2. ALB Controller (once, before any Ingress)
kubectl apply -f K8s/alb-controller/

# 3. Backend + frontend
kubectl apply -f K8s/backend/api-gateway/
kubectl apply -f K8s/backend/auth-service/
kubectl apply -f K8s/backend/product-service/
kubectl apply -f K8s/backend/payment-service/
kubectl apply -f K8s/backend/notification-service/
kubectl apply -f K8s/frontend/web-ui/

# 4. Ingress — triggers the controller to create the ALB
kubectl apply -f K8s/ingress.yaml
```

### Quick verify

```bash
kubectl get pods -n robot-shop          # all Running/Ready once images are in ECR
kubectl get svc  -n robot-shop          # ClusterIP services + external names
kubectl get ingress -n robot-shop       # shows the ADDRESS (ALB DNS) once created
kubectl get deploy,rs,pods,hpa -n robot-shop
```

### Placeholders to fill before apply

- Every `image:` is `robot-shop/<name>:1.0.0` — replace with the real ECR/Docker
  image reference produced by Stage 4 (CI) or your local `scripts/build-all.sh`.
- `postgres-config` / `redis-config` host values must be the real RDS /
  ElastiCache endpoints (from `terraform output rds_endpoint` / `redis_endpoint`).
- `postgres-secret` password must be real.

---

## 📑 Part 2 — AWS Load Balancer Controller, in-cluster install (the old `K8s/alb-controller/README.md`)

These plain Kubernetes manifests deploy the **AWS Load Balancer Controller** into
your EKS cluster **without Helm**, so you can read every line and understand it.

### Why this exists (the "ALB" part of Stage 2.9)

| Piece | Where it lives | What it does |
|-------|----------------|--------------|
| IAM role + permissions | `IaaC/modules/alb/` (Terraform) | Allows the controller to create ALBs / SGs / target groups on AWS |
| OIDC provider | `IaaC/modules/eks/` (Terraform) | Lets pods assume that IAM role (IRSA) |
| ServiceAccount + RBAC + Deployment | `K8s/alb-controller/` (kubectl) | The actual controller **pod** that runs in-cluster |
| The ALB itself | created **dynamically** when you apply an `Ingress` (Stage 3) | Controller calls AWS to build it |

> **Key idea:** you do **not** create the ALB in Terraform here. The controller
> watches for `Ingress` objects and creates the ALB on demand. That's why the
> Terraform `alb` module only creates the **IRSA role**, not an `aws_lb`.

### 1. Pre-req — the IRSA role ARN (from Terraform)

```bash
cd IaaC
terraform output -raw lb_controller_role_arn
```

Then paste it (replacing the placeholder) into `K8s/alb-controller/01-service-account.yaml`:

```yaml
annotations:
  eks.amazonaws.com/role-arn: arn:aws:iam::<ACCT>:role/<PREFIX>-lb-controller
```

### 2. Apply

```bash
kubectl apply -f K8s/alb-controller/
# or step by step:
kubectl apply -f K8s/alb-controller/01-service-account.yaml
kubectl apply -f K8s/alb-controller/02-cluster-role-binding.yaml
kubectl apply -f K8s/alb-controller/03-deployment.yaml
```

### 3. Verify

```bash
kubectl get pods -n kube-system | grep aws-load-balancer-controller
kubectl logs -n kube-system deployment/aws-load-balancer-controller -f
```

### ⚠️ Gotchas

- **Namespace / SA name must match the alb module** defaults (`kube-system` /
  `aws-load-balancer-controller`) so the IRSA trust-policy `:sub` condition
  matches. If you change either, update `IaaC/modules/alb/variables.tf` too.
- **`--cluster-name` in the Deployment must be your real cluster name**
  (e.g. `EKS_three_tier_architecture`, or `robot-shop-<env>`).
- **Image region/arch** — the default tag is for `us-east-1`; switch for other regions.
- **Webhooks (optional)** — the validating webhook is omitted (minimal install);
  core create-ALB behavior works without it.

---

## 📑 Part 3 — K8s Data-Tier design notes (the old `K8s/data/requirements.md`)

> Original intent: per-file implementation guide so the DB manifests were written
> by hand. That work is now DONE (see `K8s/postgres/*`, `K8s/redis/*`) — this
> section stays as design reference.

### Key decision: no DB pods!

RDS/ElastiCache are external managed services → you do **NOT** deploy a
Postgres/Redis **pod** (that would create a competing unmanaged DB). Instead:

```
payment-service pod  ──►  Service "postgres" (ExternalName)  ──►  RDS endpoint
   (port 5432)                 (no selectors)                       (AWS-managed)
```

A `kind: Service` with `type: ExternalName` + `externalName: <aws-endpoint>`
bridges stable K8s DNS names to the real AWS endpoints:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: postgres
  namespace: robot-shop
spec:
  type: ExternalName
  externalName: <your-rds-endpoint>   # from terraform output rds_endpoint
  ports:
    - port: 5432
      targetPort: 5432
```

### What each data-tier object must contain

- **Namespace** — `robot-shop`, labelled.
- **ExternalName Services** — `externalName` = RDS / ElastiCache endpoint
  (`terraform output rds_endpoint` / `redis_endpoint`); ports 5432 / 6379;
  distinct names (`postgres`, `redis`).
- **ConfigMaps** — non-secret keys only: `POSTGRES_HOST/PORT/DB`,
  `REDIS_HOST/REDIS_PORT`; must carry `namespace: robot-shop`.
- **Secret** — `stringData` keys `POSTGRES_USER` / `POSTGRES_PASSWORD`
  (auto base64). Never commit real passwords: dev-only in git, prod uses
  Secrets Manager + CSI driver.

### Guardrails & acceptance criteria

- ❌ No Postgres/Redis **pods**; ❌ no real credentials committed.
- ✅ Everything under `robot-shop` namespace; ✅ endpoints sourced from Terraform outputs.
- [ ] `kubectl get svc -n robot-shop` shows `postgres` + `redis` (ExternalName).
- [ ] A test pod can reach the AWS DBs through those service names.