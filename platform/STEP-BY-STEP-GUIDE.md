# 🧭 Platform Engineering — Step-by-Step Learning Guide

> **Your Practical Roadmap to Mastering Platform Engineering by Building an Internal Developer Platform (IDP)**
> Follow this structured 6-phase journey to build intuition, understand architectural trade-offs, and implement cloud-native platform standards.

---

## 🗺️ Master Curriculum Overview

```
Phase 0: Mental Models & Fundamentals
   ▼
Phase 1: Developer Experience & Golden Paths (01-developer-experience)
   ▼
Phase 2: Declarative GitOps Delivery (02-gitops-and-environments)
   ▼
Phase 3: Secure Kubernetes Multi-Tenancy (03-kubernetes-platform)
   ▼
Phase 4: Production SRE & Observability (04-observability-and-sre)
   ▼
Phase 5: Policy as Code & DevSecOps (05-security-and-governance)
   ▼
Phase 6: Reliability, FinOps & Cloud Scaling (06-reliability-and-finops)
```

---

## 📍 Phase 0: Mental Models & Fundamentals

### What You Must Understand First:
1. **The Difference Between DevOps and Platform Engineering**:
   * *DevOps* is a cultural philosophy emphasizing automation, shared responsibility, and breaking silos between dev and ops.
   * *Platform Engineering* is the discipline of designing and building self-service Internal Developer Platforms (IDPs) that scale DevOps practices across dozens of teams without linear headcount growth.
2. **The "Platform as a Product" Mindset**:
   * Developers are your customers.
   * Friction, context switching, and slow ticket queues are bugs in your platform product.
   * Paved roads (Golden Paths) must be easier to follow than building custom snowflake pipelines.

---

## 📍 Phase 1: Developer Experience (DevEx) & Service Catalogs

* **Directory**: [`01-developer-experience/`](01-developer-experience/)
* **Core Goal**: Eliminate cognitive load for developers creating new microservices.

### Step-by-Step Learning Flow:
1. **Understand the Service Catalog Problem**:
   * In growing companies, nobody knows who owns which microservice, where the git repo is, which Slack channel to page, or which dashboard monitors it.
   * **Task**: Study [`01-developer-experience/catalog-info.yaml`](01-developer-experience/catalog-info.yaml). Notice how it links the service to its owner, system, API specs, ArgoCD app, and Grafana dashboard.
2. **Design a Golden Path Template**:
   * A Golden Path provides everything a developer needs: basic project scaffold, Dockerfile, health probes (`/actuator/health/liveness`, `/actuator/health/readiness`), and CI config.
   * **Experiment**: Inspect how having standardized health probes simplifies load balancer and Kubernetes ingress integration downstream.
3. **Establish Production Readiness Scorecards**:
   * Review [`01-developer-experience/scorecards/service-readiness-scorecard.md`](01-developer-experience/scorecards/service-readiness-scorecard.md).
   * Understand the progression from Bronze (Lab) $\rightarrow$ Silver (Staging) $\rightarrow$ Gold (Production).

### Self-Assessment Questions:
* *Why should a service catalog be defined declaratively in Git (`catalog-info.yaml`) rather than configured manually in a Web UI?*
* *How do standardized health probes prevent cascading outages during rolling updates?*

---

## 📍 Phase 2: GitOps & Environmental Promotion

* **Directory**: [`02-gitops-and-environments/`](02-gitops-and-environments/)
* **Core Goal**: Make Git the single auditable source of truth for deployments across environments.

### Step-by-Step Learning Flow:
1. **Master Kustomize Base vs. Overlays**:
   * Explore [`02-gitops-and-environments/apps/base/`](02-gitops-and-environments/apps/base/) and [`apps/overlays/`](02-gitops-and-environments/apps/overlays/).
   * Understand why Kustomize is preferred over Helm for internal application deployments: no templating language, pure declarative YAML patching, and exact diffs.
2. **Automate Multi-Environment Delivery with ArgoCD**:
   * Examine [`02-gitops-and-environments/argocd-appset.yaml`](02-gitops-and-environments/argocd-appset.yaml).
   * Learn how an `ApplicationSet` generates individual environment applications (`dev`, `prod`) from a single generator list.
3. **Master the Rollback Protocol**:
   * Study [`02-gitops-and-environments/promotion-and-rollback-runbook.md`](02-gitops-and-environments/promotion-and-rollback-runbook.md).
   * Learn the difference between `git revert` (declarative, permanent history) and `argocd app rollback` (emergency cluster intervention).

### Self-Assessment Questions:
* *Why is the GitOps "Pull" model (ArgoCD in-cluster operator) more secure than a CI "Push" model (GitLab runner with cluster admin credentials)?*
* *What happens if someone manually changes a pod replica count via `kubectl scale` when ArgoCD `selfHeal: true` is active?*

---

## 📍 Phase 3: Secure Kubernetes Multi-Tenancy

* **Directory**: [`03-kubernetes-platform/`](03-kubernetes-platform/)
* **Core Goal**: Provide safe, isolated tenant environments on shared compute clusters.

### Step-by-Step Learning Flow:
1. **Enforce Compute Boundaries**:
   * Study [`03-kubernetes-platform/tenancy/namespace-quota-limits.yaml`](03-kubernetes-platform/tenancy/namespace-quota-limits.yaml).
   * Understand the role of `ResourceQuota` (hard ceiling per namespace) and `LimitRange` (default request/limit injected into unconfigured pods).
2. **Implement Zero-Trust Network Policies**:
   * Study [`03-kubernetes-platform/security/default-deny-networkpolicy.yaml`](03-kubernetes-platform/security/default-deny-networkpolicy.yaml).
   * Understand the "Default-Deny" principle: block all ingress/egress traffic by default, then explicitly whitelist only required connections (e.g., Ingress controller $\rightarrow$ App $\rightarrow$ Postgres).
3. **Codify Workload Resilience Standards**:
   * Examine [`03-kubernetes-platform/workloads/workload-best-practice-standard.yaml`](03-kubernetes-platform/workloads/workload-best-practice-standard.yaml).
   * Learn why every production service requires a `PodDisruptionBudget` (PDB) and `podAntiAffinity` across Availability Zones to survive node drains and cluster upgrades.

### Self-Assessment Questions:
* *What happens to a newly created Pod if it does not specify CPU/memory limits, but a LimitRange is present in the namespace?*
* *Why is Default-Deny NetworkPolicy essential in multi-tenant clusters to prevent lateral movement during a container breakout?*

---

## 📍 Phase 4: SRE, SLIs/SLOs & Incident Response

* **Directory**: [`04-observability-and-sre/`](04-observability-and-sre/)
* **Core Goal**: Shift operations from reactive threshold alerts to proactive, objective reliability engineering.

### Step-by-Step Learning Flow:
1. **Master the 4 Golden Signals**:
   * **Latency**: Time taken to service a request (split by 2xx vs 5xx).
   * **Traffic**: Demand on the system (Requests per Second).
   * **Errors**: Rate of failed requests.
   * **Saturation**: Resource utilization (CPU, memory, database connection pool).
2. **Define Service Level Objectives (SLOs) and SLIs**:
   * Study [`04-observability-and-sre/sli-slo-prometheus-rules.yaml`](04-observability-and-sre/sli-slo-prometheus-rules.yaml).
   * Understand why alerting on **SLI Error Budget burn rate** is superior to traditional CPU > 80% threshold alerts (which cause alert fatigue).
3. **Execute Incident Triage with Runbooks**:
   * Study [`04-observability-and-sre/incident-runbook.md`](04-observability-and-sre/incident-runbook.md).
   * Practice the diagnostic sequence: check pod restarts $\rightarrow$ inspect events $\rightarrow$ check OOMKilled states $\rightarrow$ review application logs.

### Self-Assessment Questions:
* *Why are high CPU utilization alerts often noisy, while an Availability SLI alert (<99.9% success ratio over 5m) directly reflects user impact?*
* *What is an "Error Budget" and how can platform teams use it to balance feature release velocity against system stability?*

---

## 📍 Phase 5: Policy as Code & DevSecOps

* **Directory**: [`05-security-and-governance/`](05-security-and-governance/)
* **Core Goal**: Embed security and compliance guardrails directly into the Kubernetes admission lifecycle.

### Step-by-Step Learning Flow:
1. **Enforce Policy as Code with Kyverno**:
   * Study [`05-security-and-governance/kyverno/disallow-privileged-and-require-ro-rootfs.yaml`](05-security-and-governance/kyverno/disallow-privileged-and-require-ro-rootfs.yaml).
   * Understand Kubernetes Admission Webhooks: how Kyverno intercepts API requests and rejects non-compliant pods before they can be scheduled.
2. **Eliminate Hardcoded Secrets with External Secrets Operator (ESO)**:
   * Study [`05-security-and-governance/secrets/external-secrets-store.yaml`](05-security-and-governance/secrets/external-secrets-store.yaml).
   * Understand the architecture: Secrets live in AWS Secrets Manager / HashiCorp Vault $\rightarrow$ ESO syncs them securely into ephemeral K8s Secret objects $\rightarrow$ Injected into pods via memory volumes or environment variables.
3. **Supply Chain Security (Cosign & Syft SBOM)**:
   * Learn why building container images is not enough: images must be signed cryptographically (Cosign) and accompanied by an inventory of dependencies (SBOM) to protect against supply chain attacks.

### Self-Assessment Questions:
* *How does Kyverno admission control prevent developers from accidentally running containers as the root user?*
* *What is the security risk of storing base64-encoded Kubernetes Secret YAML files in Git repositories?*

---

## 📍 Phase 6: Reliability, FinOps & Cloud Scaling

* **Directory**: [`06-reliability-and-finops/`](06-reliability-and-finops/)
* **Core Goal**: Ensure optimal cloud cost efficiency and business continuity at scale.

### Step-by-Step Learning Flow:
1. **Dynamic Compute Autoscaling with Karpenter**:
   * Study [`06-reliability-and-finops/autoscaling/karpenter-nodepool.yaml`](06-reliability-and-finops/autoscaling/karpenter-nodepool.yaml).
   * Understand the difference between the legacy Cluster Autoscaler (slow node group scaling) and Karpenter (just-in-time, instance-type agnostic provisioning with spot/on-demand balancing).
2. **FinOps Cost Allocation & Tagging Standards**:
   * Study [`06-reliability-and-finops/finops/cost-allocation-labeling.yaml`](06-reliability-and-finops/finops/cost-allocation-labeling.yaml).
   * Learn how standardizing `platform.internal/cost-center` labels allows Kubecost to generate exact chargeback reports per engineering squad.
3. **Disaster Recovery (DR) Planning**:
   * Learn the concepts of **RTO (Recovery Time Objective)** and **RPO (Recovery Point Objective)**.
   * Understand how tools like Velero back up Kubernetes manifests and persistent volume snapshots to cloud object storage.

### Self-Assessment Questions:
* *How does Karpenter auto-consolidation reduce monthly cloud compute bills during low-traffic periods?*
* *Why is cost attribution impossible without automated labeling policies enforced at pod creation time?*

---

## 🎓 Summary: Your Path to Platform Mastery

By completing and understanding each artifact across these 6 modules, you will have built an end-to-end understanding of how modern cloud platforms are architected, secured, operated, and scaled.
