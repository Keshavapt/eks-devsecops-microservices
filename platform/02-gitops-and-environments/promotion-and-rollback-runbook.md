# 🔄 GitOps Environment Promotion & Emergency Rollback Runbook

---

## 1. Environment Promotion Workflow (Dev $\rightarrow$ Staging $\rightarrow$ Prod)

1. **Step 1: Automated Dev Sync**
   - Developer merges feature branch to `main`.
   - CI builds container image `registry.internal.platform/apps/app-service:sha-a1b2c3d`.
   - CI automatically updates `02-gitops-and-environments/apps/overlays/dev/kustomization.yaml` with the new tag.
   - ArgoCD auto-syncs `platform-dev`.

2. **Step 2: Staging Verification & Smoke Tests**
   - Automated integration & e2e smoke tests trigger against staging URL.
   - SonarQube & Trivy quality gates must be 100% green.

3. **Step 3: Production Release via Pull Request**
   - Platform bot opens a promotion PR updating `02-gitops-and-environments/apps/overlays/prod/kustomization.yaml` with the approved release tag (e.g., `v1.2.4`).
   - Requires 2 peer approvals (Engineering Lead + Security/Platform SPOC).
   - Once merged, ArgoCD reconciles `platform-prod`.

---

## 2. Emergency Rollback Playbook (Target: MTTR < 3 minutes)

When an unhandled exception or 5xx spike occurs post-deployment:

### Option A: Declarative Git Revert (Standard)
```bash
git revert HEAD -m "revert: rollback prod to last stable release v1.2.3 due to incident INC-4021"
git push origin main
# ArgoCD will instantly detect drift and roll back the pods
```

### Option B: ArgoCD UI / CLI Hard Rollback (Fastest)
```bash
argocd app rollback prod-app-service
```
