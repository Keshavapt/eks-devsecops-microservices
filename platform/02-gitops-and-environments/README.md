# 02 — GitOps & Environment Management

> **Declarative, Auditable, and Reconciled Multi-Environment Delivery**

---

## 🎯 The Problem This Solves

Traditional deployments rely on push-based CI scripts (e.g., `kubectl apply` inside Jenkins or GitLab CI runners):
* **Security Risk**: CI runners require high-privilege cluster admin credentials, creating a huge attack surface.
* **Configuration Drift**: If an engineer manually tweaks a setting via `kubectl edit`, Git has no record of the change.
* **Uncertain Rollbacks**: Rolling back a failed deployment requires rerunning pipelines, which often fail mid-flight during high-stress outages.

---

## 🏛️ Architectural Concepts & Solution Design

```
┌─────────────────────────────────────────────────────────────┐
│                    GITOPS REPOSITORY                        │
│                                                             │
│   apps/base/ ──► Canonical manifest (CPU, Ports, Probes)    │
│        │                                                    │
│        ├──► apps/overlays/dev/  (Image: dev-latest, rep: 1) │
│        └──► apps/overlays/prod/ (Image: v1.2.4,     rep: 3) │
└──────────────────────────────┬──────────────────────────────┘
                               │ Declarative Pull Loop
                               ▼
┌─────────────────────────────────────────────────────────────┐
│                     ARGOCD OPERATOR                         │
│                                                             │
│   • Evaluates Git desired state vs live cluster state       │
│   • ApplicationSet automates multi-environment generation   │
│   • Auto-heals manual cluster drift back to Git state       │
└──────────────────────────────┬──────────────────────────────┘
                               │ In-Cluster Reconcile
                               ▼
┌─────────────────────────────────────────────────────────────┐
│                   KUBERNETES CLUSTER                        │
│   • Namespace: platform-dev                                 │
│   • Namespace: platform-prod                                │
└─────────────────────────────────────────────────────────────┘
```

---

## 📁 Module Artifacts

1. **[`apps/base/`](apps/base/)**:
   * Contains base [`deployment.yaml`](apps/base/deployment.yaml) and [`kustomization.yaml`](apps/base/kustomization.yaml).
   * Defines non-negotiable standards (non-root security context, resource requests/limits, health probes).
2. **[`apps/overlays/`](apps/overlays/)**:
   * [`dev/kustomization.yaml`](apps/overlays/dev/kustomization.yaml): Sets `dev-` prefix and single replica.
   * [`prod/kustomization.yaml`](apps/overlays/prod/kustomization.yaml): Sets `prod-` prefix, pinned immutable tag (`v1.2.4`), and 3 replicas.
3. **[`argocd-appset.yaml`](argocd-appset.yaml)**:
   * Uses an `ApplicationSet` generator to create environment-scoped ArgoCD applications dynamically.
4. **[`promotion-and-rollback-runbook.md`](promotion-and-rollback-runbook.md)**:
   * Step-by-step procedure for promoting images via Pull Requests and executing sub-3-minute rollbacks.

---

## 💡 Practical Learning Exercises

1. **Exercise 1 · Render Kustomize Overlays**:
   * Inspect how the base manifest transforms between environments.
   * Notice how `prod` changes the replica count from 1 to 3 and pins an immutable semantic tag without modifying `base/deployment.yaml`.
2. **Exercise 2 · Trace the Revert Path**:
   * Review [`promotion-and-rollback-runbook.md`](promotion-and-rollback-runbook.md).
   * *Question*: Why is creating a `git revert` commit preferred over manual CLI overrides during production incidents?

---

## ⚠️ Failure Modes & How the Platform Prevents Them

* **Secret Exposure**: Putting plain Kubernetes Secrets in Git leaks credentials. *Solution: Secrets are referenced via External Secrets Operator or Sealed Secrets, never stored in plain text.*
* **Silent Drift**: Out-of-band manual changes make debugging impossible. *Solution: ArgoCD `selfHeal: true` automatically overwrites unauthorized manual cluster edits.*
