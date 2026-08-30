# 🐛 Issues Faced & Fixes — Debug Log

> **Living debug journal** for the build. One section per issue: *Symptom → Root cause → Fix → Lesson*.
> Pairs with [`BUILD-PLAN.md`](BUILD-PLAN.md) (progress) and [`RUNBOOK.md`](RUNBOOK.md) (runbook).
> All issues below occurred during the **Stage 2 → 3 build (27-Aug)** unless dated otherwise.

**Index**

| # | Area | Issue | Severity |
|---|------|-------|----------|
| 1 | Terraform · IAM | Duplicate `aws_iam_role.role` resources | 🔴 block |
| 2 | Terraform · IAM | `policy_arn` referencing a non-existent resource | 🔴 block |
| 3 | Terraform · root | HCL pasted without `#` inside `module "iam"` block | 🔴 block |
| 4 | Terraform · root | Duplicate `variable "environment"` declaration | 🔴 block |
| 5 | Helm | Duplicate template helper definition | 🟠 lint fail |
| 6 | Helm | Unquoted image ref → invalid YAML when tag empty | 🟠 render fail |
| 7 | K8s | ConfigMap `name:` placed under `labels:` instead of `metadata:` | 🔴 apply fail |
| 8 | K8s | Secret template leftovers (name/namespace/encoding) | 🟠 correctness |
| 9 | Terraform · EKS | Node group AMI rejected for k8s 1.30 | 🔴 apply fail |
| 10 | Terraform · EKS | `ami_type` value not in provider enum | 🟡 plan fail |
| 11 | Terraform · EKS | CoreDNS addon stuck DEGRADED → 20-min timeout | 🔴 apply fail |
| 12 | kubectl | `connection refused 127.0.0.1:56572` | 🟡 config |
| 13 | Manifests | Bulk `sed` edit swallowed the `image:` key | 🟠 correctness |
| 14 | Terraform · data | RDS/ElastiCache endpoints missing (module not implemented) | 🟠 blocker |

---

## 1 · Duplicate `aws_iam_role.role` resources — 🔴

- **Symptom:** `terraform validate` fails with a duplicate-resource error — two `resource "aws_iam_role" "role"` blocks (one intended for the cluster, one for nodes) shared the same label and one assume-role document.
- **Root cause:** scaffold copied a role twice. Terraform resource *labels* must be unique within a module — the label, not the `name`, is the identity used in references.
- **Fix:** rebuilt with distinct labels: `aws_iam_role.cluster` (trust = `eks.amazonaws.com`) and `aws_iam_role.node` (trust = `ec2.amazonaws.com`), each with its own `aws_iam_policy_document`.
- **Lesson:** resource **label** = internal reference handle; `name`/`name_prefix` = AWS-side name. Never clone a block without renaming both.

## 2 · `policy_arn` referencing a non-existent `aws_iam_policy` — 🔴

- **Symptom:** role policy attachments pointed at `aws_iam_policy.cluster_role.arn` — a resource never declared (only `aws_iam_policy_document` data sources existed, which have no ARN).
- **Root cause:** confusion between the IAM layers: **trust policy** (who may assume) → **role** (`aws_iam_role`) → **permissions** (attached policy ARNs).
- **Fix:** attached AWS-managed ARNs directly — cluster → `AmazonEKSClusterPolicy`; node → `AmazonEKSWorkerNodePolicy` + `AmazonEKS_CNI_Policy` + `AmazonEC2ContainerRegistryReadOnly`.
- **Lesson:** `data "aws_iam_policy_document"` defines a *document*, not a policy object. Managed policies attach by known ARN — no resource needed.

## 3 · HCL pasted without `#` inside `module "iam"` — 🔴

- **Symptom:** root `main.tf` invalid — three argument lines inside `module "iam"` lost their comment markers during a doc edit.
- **Root cause:** long prose kept *inside* an active HCL block.
- **Fix:** re-commented the lines.
- **Lesson:** keep module-wiring notes *above* the block, not inside it.

## 4 · Duplicate `variable "environment"` — 🔴

- **Symptom:** root `variables.tf` declared `variable "environment"` twice (added during Stage 2.9 edits).
- **Root cause:** appending variables without checking existing declarations.
- **Fix:** removed the duplicate.
- **Lesson:** `grep 'variable "' variables.tf` before adding — same trap as duplicate YAML keys.

---

## 5 · Duplicate Helm template helper — 🟠

- **Symptom:** `helm lint` / `helm template` failed: a `define` helper declared twice in `templates/_helpers.tpl`.
- **Root cause:** appending new helpers without noticing an existing definition of the same name.
- **Fix:** kept one canonical `define`, removed the duplicate.
- **Lesson:** `_helpers.tpl` is a shared namespace — `grep 'define "robot-shop.'` before adding.

## 6 · Unquoted Helm image ref broke YAML — 🟠

- **Symptom:** `helm template` produced invalid YAML when an image tag was empty.
- **Root cause:** template emitted `image: {{ ... }}` without quoting; a bare rendered value broke the mapping.
- **Fix:** all rendered string values now pass through `| quote`.
- **Lesson:** in Helm templates, quote every rendered scalar — `{{ ... | quote }}` is cheap insurance.

## 7 · ConfigMap `name:` nested under `labels:` — 🔴

- **Symptom:** `redis-config` ConfigMap had no top-level `metadata.name` (accidentally indented inside `labels:`) → apply fails ("name is required").
- **Root cause:** YAML indentation slip while renaming the object.
- **Fix:** moved `name:` up to `metadata:` level; confirmed `namespace: robot-shop` present.
- **Lesson:** every object needs `metadata.name` + `metadata.namespace`. Check with `kubectl apply --dry-run=client -f <file>`.

## 8 · Secret template leftovers — 🟠

- **Symptom:** `postgres/secret.yaml` had scaffold name `dotfile-secret`, no namespace, placeholder value under `data:`.
- **Root cause:** copied template not fully adapted.
- **Fix:** renamed `postgres-secret`, added namespace, switched to `stringData:` (K8s encodes base64 for you).
- **Lesson:** `data:` = you pre-encode; `stringData:` = K8s encodes. Keep real secrets out of git even in dev; prod → Secrets Manager + CSI.

## 9 · Node group AMI rejected for Kubernetes 1.30 — 🔴 (apply-time)

- **Symptom:** `terraform apply` failed: `InvalidParameterException: Requested AMI for this version 1.30 is not supported` on `aws_eks_node_group`. Cluster itself created fine.
- **Root cause:** no `ami_type` set → provider default `AL2_x86_64` → **AL2 EKS AMIs are no longer published for new 1.30 clusters**.
- **Fix:** pinned `ami_type = var.node_ami_type` (new variable, default `AL2023_x86_64_STANDARD`). Re-apply → node `Ready` on Amazon Linux 2023, `v1.30.14`.
- **Lesson:** pin the AMI family explicitly for EKS node groups — AL2 defaults are legacy for new clusters.

## 10 · `ami_type` value not in provider enum — 🟡

- **Symptom:** `terraform plan` error: `expected ami_type to be one of [...], got AL2023_x86_64`.
- **Root cause:** guessed value; provider enforces an exact enum — AL2023 variants are suffixed (`AL2023_x86_64_STANDARD`, `AL2023_ARM_64_STANDARD`, `_NVIDIA`, `_NEURON`), unlike AL2's plain names.
- **Fix:** default changed to `AL2023_x86_64_STANDARD` (t3.medium = plain x86).
- **Lesson:** the validation error lists every valid answer — read it. `t4g.*` → `AL2023_ARM_64_STANDARD`.

## 11 · CoreDNS addon DEGRADED → 20-minute apply timeout — 🔴 (apply-time)

- **Symptom:** `waiting for EKS Add-On (coredns) create: timeout ... last state: 'DEGRADED'`; apply aborted, state lock released. (The *"will remove the add-on and purge configuration"* warning was benign — nothing had been created yet.)
- **Root cause:** coredns runs as a 2-replica **Deployment**; the node group (issue #9) had failed → zero nodes → pods could never schedule. Addon config itself was fine.
- **Fix:** `depends_on = [aws_eks_node_group.this]` on the coredns addon. Re-apply → CoreDNS 2/2 Running.
- **Lesson:** order resources by *runtime* dependencies, not just data dependencies — addons that run pods need nodes first.

## 12 · `kubectl` → `connection refused 127.0.0.1:56572` — 🟡 (post-apply)

- **Symptom:** after successful apply + `aws eks update-kubeconfig`, `kubectl get nodes` dialed `127.0.0.1:56572` and was refused.
- **Root cause:** kubeconfig mix-up — EKS context written to `~/.kube/config-aws`, but plain `kubectl` read default `~/.kube/config` whose current-context was a stale local kind cluster (`kind-local-multi`).
- **Fix:** use the `~/.zshrc` aliases — `k-aws` / `k-local` — or `--kubeconfig ~/.kube/config-aws`. Verified node `Ready`, CoreDNS 2/2.
- **Lesson:** this is the BUILD_PLAN guardrail ("separate kubeconfig paths"). Diagnose with `kubectl config current-context` / `get-contexts` before blaming the cluster.

## 13 · Bulk `sed` swallowed the `image:` key — 🟠 (manifest edit)

- **Symptom:** after rewriting image refs to ECR URIs, `grep 'image:'` on deployments returned nothing — lines read `<ECR-URI>:1.0.0` with the key gone.
- **Root cause:** sed pattern `s|image: robot-shop/|$A/robot-shop/|` replaced the whole match *including* the `image: ` prefix.
- **Fix:** second pass with a capture group restored the key; all 6 files re-validated with ruby `YAML.load_file`.
- **Lesson:** after bulk rewrites, grep for the text you expected to *keep*, not just what you changed — and re-parse every touched file. Capture groups protect preserved text.

## 14 · RDS/ElastiCache endpoints missing — 🟠 (blocker, OPEN)

- **Symptom:** runbook Step 5 can't run — `terraform output rds_endpoint redis_endpoint` has nothing to output; K8s data-tier placeholders (`externalName:`, `POSTGRES_HOST`, `REDIS_HOST`) unfilled.
- **Root cause:** not a bug — `module "data"` is still commented out in `IaaC/main.tf` and `IaaC/modules/data/` is still comment-guides, so RDS/ElastiCache were never applied. (Related: root `outputs.tf` lacked `cluster_name` / `lb_controller_role_arn` — **added**.)
- **Fix:** pending — implement `IaaC/modules/data/` (per in-file guides), uncomment `module "data"`, `terraform apply`, fill endpoints, then `kubectl rollout restart deploy -n robot-shop` (env vars bind at pod start).
- **Lesson:** "the apply succeeded" ≠ "everything intended exists" — diff the intended module list against `terraform state list` / root wiring.

## 15 · CloudFormation `TerminationProtection` blocked the eksctl stack delete — 🟡 (cleanup, 27-Aug)

- **Symptom:** `aws cloudformation delete-stack --stack-name eksctl-cluster1-cluster` → `ValidationError: Stack cannot be deleted while TerminationProtection is enabled`.
- **Root cause:** eksctl sets termination protection on its cluster stack by default — plain `delete-stack` is refused even though the EKS cluster itself was already gone (zombie network: VPC + NAT gateway + EIP kept billing ~$33/mo).
- **Fix:** `aws cloudformation update-termination-protection --no-enable-termination-protection --stack-name <stack> --region us-east-1` → then `delete-stack`. NAT + EIP released within minutes; empty VPC shell finishes async.
- **Lesson:** after destroying a cluster, always audit for **orphaned networks from old experiments** (`describe-nat-gateways`, `describe-addresses`, `describe-vpcs`) — the NAT/EIP keep billing silently long after the cluster is forgotten. Delete via the tool that created it (CF stack for eksctl, Terraform for IaC) so nothing is orphaned.


