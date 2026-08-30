# 🛠️ RUNBOOK — execution commands, cost workflows, local dev

> **The do-this-then-that manual.** Overview lives in [`README.md`](README.md),
> task tracking in [`BUILD-PLAN.md`](BUILD-PLAN.md), debug log in [`issues_faced.md`](issues_faced.md).
>
> **Environment constants:** region `us-east-1` · account `010545334626` ·
> cluster `EKS_three_tier_architecture` · state bucket `kpt-devvpc` · runner `3.238.75.49` (SonarQube `:9000`)
>
> **kubectl context guardrail:** default `~/.kube/config` points at a LOCAL kind cluster.
> Use aliases `k-aws` (switch to EKS) / `k-local` (switch back), or pass
> `--kubeconfig ~/.kube/config-aws` per command.

---

## 1 · Local development (daily, free)

```bash
./scripts/build-all.sh    # build 5 backend + web-ui images, tagged from VERSION (→ :1.0.0)
./scripts/test-all.sh     # run all 5 → expect 5/5 health checks PASS

k-local                                        # switch kubeconfig to the local kind cluster
helm template dev K8s/helm -f K8s/helm/values-dev.yaml | kubectl apply -f -   # deploy locally
```

> Docker-compose was dropped in favor of **VERSION-tagged images** + a local test gate.

---

## 2 · Cloud bring-up — full runbook (executed 27-Aug; kept for re-creating the stack)

### Step 1 · Create the Terraform user (AWS CLI)

```bash
aws iam create-user --user-name terraform-dev
aws iam put-user-policy --user-name terraform-dev \
  --policy-name terraform-dev-inline \
  --policy-document file://IaaC/policies/terraform-dev.json
aws iam create-access-key --user-name terraform-dev   # copy AccessKeyId / SecretAccessKey
aws configure    # paste keys; region = us-east-1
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
aws eks update-kubeconfig --name EKS_three_tier_architecture --region us-east-1 \
  --kubeconfig ~/.kube/config-aws        # guardrail: separate kubeconfig
kubectl get nodes                        # nodegroup Ready
```

### Step 4 · Deploy the app (two equivalent paths)

**Path A · YAML-first** (`kubectl`, one concern per file):

```bash
kubectl apply -f K8s/namespace.yaml            # 0. namespace first
kubectl apply -f K8s/postgres/ -f K8s/redis/  #  1. data-tier config (needs real endpoints)
kubectl apply -f K8s/alb-controller/           # 2. LB controller (once, before Ingress)
kubectl apply -Rf K8s/backend/ -Rf K8s/frontend/   # 3. workloads
kubectl apply -f K8s/ingress.yaml              # 4. triggers the ALB creation
```

**Path B · Helm chart** (same resources, parameterised):

```bash
helm upgrade --install robot-shop K8s/helm -n robot-shop \
  --create-namespace -f K8s/helm/values-dev.yaml \
  --set images.tag=<CI_COMMIT_SHORT_SHA>
```

**Verify:**

```bash
kubectl get pods -n robot-shop        # all Running/Ready once images are in ECR
kubectl get svc  -n robot-shop        # ClusterIP + ExternalName services
kubectl get ingress -n robot-shop     # ADDRESS = ALB DNS once created
kubectl get deploy,hpa -n robot-shop
```

### Step 5 · Fill the DB placeholders (PENDING — needs data module)

```bash
terraform apply        # after implementing + uncommenting module "data"
terraform output rds_endpoint redis_endpoint   # → paste into the 2 service.yaml externalName values
kubectl rollout restart deploy -n robot-shop   # env vars set at POD START — config changes need a restart
```

### Step 6 · Push images to ECR (repeat for every new version)

```bash
export AWS_ACCOUNT=010545334626 REGION=us-east-1
aws ecr get-login-password --region $REGION | \
  docker login --username AWS --password-stdin $AWS_ACCOUNT.dkr.ecr.$REGION.amazonaws.com

./scripts/build-all.sh                       # build 6 images → robot-shop/<name>:<VERSION>

# first time only — create repos (scan-on-push enabled):
for r in api-gateway auth-service product-service payment-service notification-service web-ui; do
  aws ecr create-repository --repository-name robot-shop/$r --region $REGION \
    --image-scanning-configuration scanOnPush=true
done

# tag + push:
for r in api-gateway auth-service product-service payment-service notification-service web-ui; do
  docker tag  robot-shop/$r:1.0.0 $AWS_ACCOUNT.dkr.ecr.$REGION.amazonaws.com/robot-shop/$r:1.0.0
  docker push $AWS_ACCOUNT.dkr.ecr.$REGION.amazonaws.com/robot-shop/$r:1.0.0
done
```

### Step 7 · Wire the Load Balancer Controller (before Ingress)

```bash
terraform output -raw lb_controller_role_arn    # output in IaaC/outputs.tf
# → paste into K8s/alb-controller/01-service-account.yaml annotation eks.amazonaws.com/role-arn
# → set --cluster-name in 03-deployment.yaml to EKS_three_tier_architecture
kubectl apply -f K8s/alb-controller/
kubectl -n kube-system get pods | grep aws-load-balancer-controller   # expect Running
```

### Step 8 · Deploy → verify → get the ALB DNS

```bash
kubectl get pods -n robot-shop     # all Running/Ready (images pull from ECR)
kubectl get ingress -n robot-shop  # ADDRESS appears once the controller builds the ALB
```

> **Apply-time lessons learned (already fixed in code, see `issues_faced.md` #9–11):**
> 1. Node group needs `ami_type = "AL2023_x86_64_STANDARD"` (AL2 AMIs gone for new 1.30 clusters).
> 2. The `coredns` addon must be created **after** the node group (`depends_on`), else terraform times out DEGRADED.
>
> **Data tier still placeholder — do NOT apply yet:** `externalName:` in
> `K8s/postgres/service.yaml` + `K8s/redis/service.yaml`, `POSTGRES_HOST`/`REDIS_HOST`
> ConfigMaps, `postgres-secret`. Blocker: `IaaC/modules/data/` still commented out in `IaaC/main.tf`.

---


## 3 · 💰 Cost workflows — two-mode workflow (pay for EKS only on deploy days)

> EKS stack (control plane $73 + node $30 + NAT $33 ≈ **$136/mo**) is the expensive part —
> but CI/CD doesn't need it; the **EC2 runner + SonarQube ($30/mo)** does.
> So: **destroy EKS between deploys, keep CI/CD alive, develop against a LOCAL cluster
> daily, bring EKS up only on deploy days.** Average bill drops from ~$170 → **~$63/mo**.

### 3.1 What is charging you right now (approx, us-east-1)

| Resource | Created by | ~$/month | Can it be "paused"? |
|---|---|---|---|
| EKS control plane | terraform (`module.eks`) | **$73** | ❌ No — keep or destroy |
| EKS node (t3.medium) | terraform (node group) | **$30** | ✅ scale to 0 |
| NAT Gateway | terraform (`module.vpc`) | **$33** + $0.045/GB | ❌ No |
| EC2 CI runner / SonarQube (t3.medium) | terraform (`module.compute`) | **$30** + EBS | ✅ stop instance |
| ALB (once Ingress applied) | LBC (dynamic, NOT terraform) | **$16** + LCU | ❌ delete Ingress |
| RDS PostgreSQL (once data module applied) | terraform (`module.data`) | $13–30 (Multi-AZ ×2) | ❌ snapshot & destroy |
| ElastiCache Redis (once data module applied) | terraform (`module.data`) | ~$12 | ❌ destroy |
| EIP | terraform (`module.compute`) | $3.6 **only when unattached/stopped** | release if idle |
| ECR images (6 repos) | manual push | ~$0.1/GB — pennies | keep |
| S3 state bucket `kpt-devvpc` | manual | pennies | **keep** (holds your state!) |

> **Current live bill ≈ $170/month** with everything up. For a learning project,
> create → deploy → verify → destroy same-day costs **~$0.50**.

### 3.2 Level 1 — daily pause (minutes, keeps everything)

```bash
k-aws   # or: export KUBECONFIG=~/.kube/config-aws
helm uninstall robot-shop -n robot-shop || kubectl delete ns robot-shop
```

### 3.3 Level 2 — pause without destroying infra (saves ~$60/mo)

```bash
# a. Scale the node group to zero (state untouched; main.tf has ignore_changes=[desired_size])
aws eks update-nodegroup-config --cluster-name EKS_three_tier_architecture \
  --nodegroup-name robot-shop-dev-nodes \
  --scaling-config minSize=0,maxSize=0,desiredSize=0 --region us-east-1

# b. Stop the EC2 runner (SonarQube EBS preserved; EIP still bills $3.6/mo when stopped)
aws ec2 stop-instances --instance-ids i-0ef7da62d122ad3e9 --region us-east-1
```

**Restart:** start the instance, re-run `update-nodegroup-config` with min=1/max=2/desired=1.

### 3.4 Part 1 · Daily mode — local dev + CI/CD (EKS destroyed)

**One-time switch to CI-only mode** (destroy EKS, keep everything else):

```bash
# 0. Precondition — no Ingress may exist (else orphaned ALB bills forever): §4 Step 1
kubectl delete ingress -n robot-shop --all --kubeconfig ~/.kube/config-aws

# 1. Comment out module "eks" and module "alb" (and "data") in IaaC/main.tf
#    (keep "vpc", "security", "compute", "iam" — iam roles are free and reusable)

# 2. Apply → destroys cluster/nodegroup/addons/OIDC/IRSA-role, keeps VPC + runner + state
cd IaaC/ && terraform apply -var-file=terraform.tfvars -backend-config=environments/dev.backend.hcl
```

**What remains alive (the everyday toolchain):** runner+SonarQube ($30/mo quality gate),
GitLab CI (free, pushes to ECR), ECR repos (pennies), S3 state (pennies), local kind cluster (free).

**The daily loop (no cloud cost):**

```bash
k-local
./scripts/build-all.sh && ./scripts/test-all.sh   # 5/5 health gate locally
helm template dev K8s/helm -f K8s/helm/values-dev.yaml | kubectl apply -f -
git push origin stage2                            # CI: SonarQube gate → ECR push
```

> Verify images landed: `aws ecr list-images --repository-name robot-shop/api-gateway --region us-east-1`

### 3.5 Part 2 · Deploy day — bring EKS up, ship, tear down

```bash
# 1. Uncomment module "eks" + "alb" (+ "data") in IaaC/main.tf
cd IaaC/
terraform plan   -var-file=terraform.tfvars -backend-config=environments/dev.backend.hcl   # expect ALL "+"
terraform apply  -var-file=terraform.tfvars -backend-config=environments/dev.backend.hcl   # ~15-20 min

# 2. Connect + verify
k-aws && kubectl get nodes && kubectl get pods -n kube-system | grep coredns

# 3. Wire LBC role-arn (§2 Step 7), then deploy (§2 Step 4 Path A or B)
terraform output -raw lb_controller_role_arn
helm upgrade --install robot-shop K8s/helm -n robot-shop \
  --create-namespace -f K8s/helm/values-dev.yaml --set images.tag=<tag CI pushed>
kubectl get ingress -n robot-shop    # ADDRESS = ALB DNS

# 4. Done for the day? Tear back down → §4 full teardown (~$0.60/day total)
```

> ⚡ **Tear-down side + orphan sweep is automated:** `./scripts/teardown-all.sh --yes`
> (preview first with `--dry-run`).

---

## 4 · Full teardown — reverse creation order (manual reference)

> **Rule: tear down in the exact REVERSE order you created things.**

### Step 1 · Delete Ingress first (ALB dies with the controller — kill it explicitly)

```bash
kubectl delete ingress -n robot-shop --all --kubeconfig ~/.kube/config-aws
kubectl -n kube-system scale deploy/aws-load-balancer-controller --replicas=0   # optional
aws elbv2 describe-load-balancers --region us-east-1 \
  --query 'length(LoadBalancers[?contains(LoadBalancerName, `k8s-robot`)])'    # verify 0 after ~1-2 min
```

> ⚠️ **Never destroy the cluster while an Ingress/ALB exists** — the ALB + SGs become
> orphaned resources billing forever, visible only in the console.

### Step 2 · Snapshot & destroy the data tier (ONLY once `module "data"` is applied)

### Step 3 · Destroy the Terraform stack (LIFO: nodegroup → addons → cluster → OIDC → IAM → runner → NAT → VPC)

```bash
cd IaaC/
terraform destroy -var-file=terraform.tfvars -backend-config=environments/dev.backend.hcl
# review EVERY line before typing yes — ~10-15 min
```

> ⚠️ **`prevent_destroy` gotcha:** `modules/compute` protects the EC2 runner with
> `lifecycle { prevent_destroy = true }` — destroy will **refuse** to complete.
> Temporarily comment that lifecycle block out, re-run destroy, then restore it.

### Step 4 · Manual leftovers Terraform does NOT manage

```bash
# 1. EIP — release any orphaned address:
aws ec2 describe-addresses --region us-east-1       # anything unattached?
aws ec2 release-address --allocation-id <eipalloc-...> --region us-east-1

# 2. ECR images (optional — pennies, but clean):
for r in api-gateway auth-service product-service payment-service notification-service web-ui; do
  aws ecr delete-repository --repository-name robot-shop/$r --force --region us-east-1 || true
done

# 3. CloudWatch log groups from EKS (silent penny-drains):
aws logs describe-log-groups --region us-east-1 --log-group-name-prefix /aws/eks \
  --query 'logGroups[].logGroupName' --output text | tr '\t' '\n' | \
  while read g; do aws logs delete-log-group --log-group-name "$g" --region us-east-1; done

# 4. IAM user terraform-dev — KEEP if rebuilding (it's free); else delete keys + user.

# 5. KEEP: S3 bucket kpt-devvpc — your STATE lives here. Destroying it means terraform
#    can never "see" the old resources again (imports needed). Costs pennies.
```

### Step 5 · Local cleanup (optional)

```bash
kubectl config delete-context arn:aws:eks:us-east-1:010545334626:cluster/EKS_three_tier_architecture \
  --kubeconfig ~/.kube/config-aws    # stale context is harmless if left
```

---

## 5 · Bring-up checklist (reverse of teardown — details in §2)

1. `cd IaaC/ && terraform init -backend-config=environments/dev.backend.hcl` — state bucket intact
2. `terraform plan` → expect ALL resources as `+` (fresh create)
3. `terraform apply` (~15–20 min)
4. `k-aws` → `kubectl get nodes`
5. Re-push images if ECR repos were deleted (§2 Step 6)
6. Deploy the app (§2 Step 4, Path A or B)
7. If data tier was destroyed: re-apply, then re-fill endpoints (§2 Step 5)

---

## 6 · Reference notes

### 6.1 AWS Load Balancer Controller (in-cluster, NO Helm)

| Piece | Where it lives | What it does |
|-------|----------------|--------------|
| IAM role + permissions | `IaaC/modules/alb/` (Terraform) | Lets the controller create ALBs / SGs / target groups on AWS |
| OIDC provider | `IaaC/modules/eks/` (Terraform) | Lets pods assume that IAM role (IRSA) |
| ServiceAccount + RBAC + Deployment | `K8s/alb-controller/` (kubectl) | The actual controller **pod** running in-cluster |
| The ALB itself | created **dynamically** when an `Ingress` is applied | Controller calls the AWS API to build it |

> **Key idea:** you do **not** create the ALB in Terraform — the controller watches
> `Ingress` objects and creates the ALB on demand. That's why the `alb` module only
> makes the **IRSA role**, not an `aws_lb`.

**Gotchas:** namespace/SA must stay `kube-system` / `aws-load-balancer-controller`
(or update the trust-policy in `IaaC/modules/alb/main.tf`); `--cluster-name` in
`03-deployment.yaml` must be the real cluster name; controller image tag is for
`us-east-1`; validating webhook omitted (minimal install).

### 6.2 Data-tier design notes

**Key decision — no DB pods:** RDS/ElastiCache are AWS-managed; an `ExternalName`
Service bridges a stable K8s DNS name to the real AWS endpoint:

```
payment-service pod ──► Service "postgres" (ExternalName) ──► RDS endpoint
     (port 5432)            (no selectors)                    (AWS-managed)
```

**Rules:** ExternalName Services named `postgres`/`redis` (endpoints from terraform
outputs, ports 5432/6379); ConfigMaps hold non-secret keys only; Secret uses
`stringData` (dev-only in git — prod uses Secrets Manager + CSI driver).
❌ Never deploy DB pods · ❌ never commit real credentials.

---

> ⚠️ **Order is everything:** Ingress before cluster · snapshot before data destroy ·
> `prevent_destroy` off before `terraform destroy` · state bucket NEVER.
>
> ⚠️ **Secrets:** all `*.pem`, `*.key`, `.env` are gitignored — never commit keys/credentials.

```bash
cd IaaC/
# create a final snapshot first:
# aws rds delete-db-instance --db-instance-identifier <id> \
#   --final-db-snapshot-identifier robot-shop-dev-final --region us-east-1
# then comment out module "data" in main.tf → terraform apply (destroys RDS + Redis)
```


