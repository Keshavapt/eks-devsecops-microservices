# 📋 BUILD-PLAN — machine-parseable task checklist

> Task tracking for the build. Execution commands live in [`RUNBOOK.md`](RUNBOOK.md),
> overview in [`README.md`](README.md), design blueprint in [`t-3-architecture2.md`](t-3-architecture2.md).
>
> **Status legend:** `todo` · `in-progress` · `done` · `blocked`

```yaml
project: a-3tier-architecture
repo: gitlab.com/ptkesava/a-3tier-architecture
branch: stage2
stages:
  - id: S0
    name: Bootstrap
    status: done
    tasks:
      - {id: S0.1, task: repo-root + git init,                        status: done, skills: [Git.Workflow]}
      - {id: S0.2, task: README.md + .gitignore (no secrets tracked), status: done, skills: [DevSecOps.Governance]}

  - id: S1
    name: Application source (P0)
    status: done
    tasks:
      - {id: S1.1, task: "5 microservices: api-gateway, auth, product, payment, notification", status: done, skills: [Docker.MultiStage, Microservices.Architecture]}
      - {id: S1.2, task: "frontend web-ui (nginx :8085)",            status: done, skills: [Nginx.Configuration]}
      - {id: S1.3, task: per-service pom.xml + Dockerfiles,          status: done, skills: [Docker.Optimization]}
      - {id: S1.4, task: VERSION tag policy (common/image-tag.sh),   status: done, skills: [CI/CD.Versioning]}
      - {id: S1.5, task: build-all.sh / test-all.sh — 5/5 health PASS, status: done, skills: [Testing.Integration]}

  - id: S2
    name: Infrastructure (P1-P2)
    status: in-progress
    tasks:
      - {id: S2.1, task: VPC module (2 public + 2 private subnets, IGW/NAT),     status: done, skills: [Terraform.VPC, AWS.Networking]}
      - {id: S2.2, task: "security module (SSH:22, SonarQube:9000 restricted)",    status: done, skills: [AWS.SecurityGroups, DevSecOps.Hardening]}
      - {id: S2.3, task: compute module (EC2 CI runner + prevent_destroy),       status: done, skills: [Terraform.Lifecycle, AWS.EC2]}
      - {id: S2.4, task: S3 remote state + S3 lockfile (backend.tf),             status: done, skills: [Terraform.RemoteState, AWS.S3]}
      - {id: S2.5, task: eks + iam + alb modules (coded),                        status: done, skills: [AWS.EKS, AWS.IAM.IRSA]}
      - {id: S2.6, task: first cloud apply (dev) — cluster live us-east-1,       status: done, skills: [AWS.EKS.Deploy]}
      - {id: S2.7, task: data module (RDS + ElastiCache) implement + apply,      status: todo, skills: [AWS.RDS, AWS.ElastiCache]}

  - id: S3
    name: Kubernetes manifests (P3)
    status: in-progress
    tasks:
      - {id: S3.1, task: namespace + data-tier ExternalName services,            status: done, skills: [Kubernetes.Workloads, Kubernetes.Services]}
      - {id: S3.2, task: alb-controller manifests (SA+RBAC+Deployment),          status: done, skills: [Kubernetes.Controllers, AWS.ALBController]}
      - {id: S3.3, task: backend deployments + svc + configmap + hpa,            status: done, skills: [Kubernetes.Workloads, Kubernetes.HPA]}
      - {id: S3.4, task: frontend + ALB ingress,                                 status: done, skills: [Kubernetes.Ingress]}
      - {id: S3.5, task: Helm chart (lint PASS, dev/prod render clean),          status: done, skills: [Helm.Packaging]}
      - {id: S3.6, task: cluster apply — pods Running/Ready, ALB provisioned,    status: blocked, skills: [Kubernetes.Deployment]}
      - {id: S3.7, task: reliability — probes/limits/HPA validation,             status: todo, skills: [Kubernetes.Reliability]}

  - id: S4
    name: CI/CD (P5)
    status: todo
    tasks:
      - {id: S4.1, task: .gitlab-ci.yml — compile/test → SonarQube → Trivy → build → push, status: todo, skills: [GitLabCI.Pipelines, DevSecOps.Trivy]}
      - {id: S4.2, task: sonar-project.properties quality gate,                  status: todo, skills: [DevSecOps.SonarQube]}
      - {id: S4.3, task: wire common/gitlab-ci-build.yml + image-tag.sh,         status: todo, skills: [GitLabCI.Templates]}
      - {id: S4.4, task: optional Terraform plan/apply in CI,                    status: todo, skills: [GitLabCI.IaC]}

  - id: S5
    name: GitOps (P6)
    status: todo
    tasks:
      - {id: S5.1, task: argocd/application.yaml → K8s/helm sync,                status: todo, skills: [GitOps.ArgoCD]}
      - {id: S5.2, task: drift/auto-prune policy (prune off until stable),       status: todo, skills: [GitOps.Reliability]}
```

## Progress summary

| Stage | Status |
|---|---|
| 0 · Bootstrap | ✅ done |
| 1 · 5 app services | ✅ done 24-Aug (5/5 health PASS on :1.0.0) |
| 2 · Infra + EKS | [~] applied 27-Aug — cluster live; **data module (RDS/ElastiCache) pending** |
| 3 · K8s manifests | [~] coded + images in ECR 27-Aug; **deploy pending** (DB endpoints + LBC role-arn) |
| 4 · CI/CD | ⬜ not started |
| 5 · ArgoCD | ⬜ not started |

## Stage gates

- **S2 gate:** `terraform validate` 0 errors ✅ · cluster `EKS_three_tier_architecture` live, node Ready (AL2023, v1.30.14), CoreDNS 2/2.
- **S3 gate:** `kubectl get pods -n robot-shop` all Running/Ready; ingress provisions ALB. Two paths: YAML-first (`kubectl apply -Rf K8s/`) or chart (`helm upgrade --install robot-shop K8s/helm`).
- **S4 gate:** pipeline 5 stages green; immutable tag pushed to ECR; CI tag is what manifests reference.
- **S5 gate:** ArgoCD syncs from `K8s/helm/`; drift auto-corrected; auto-prune off until stable.

## Guardrails (honored throughout)

- [x] G1 · S3 state + server-side encryption + S3 lockfile (`use_lockfile = true`)
- [x] G2 · least-privilege networking: restrict SSH (22) + SonarQube (9000) to authorized CIDRs
- [x] G3 · `prevent_destroy` + `ignore_changes` on the EC2 runner
- [x] G4 · cost workflows — `./scripts/teardown-all.sh` + two-mode billing
- [ ] G5 · separate kubeconfigs (`~/.kube/config-local` vs `~/.kube/config-aws`)
- [ ] G6 · deterministic image tags (`$CI_COMMIT_SHORT_SHA` / semantic) — never `latest`
- [ ] G7 · explicit requests/limits + liveness/readiness probes on every pod

## Key decisions log

- ✅ Own Terraform modules (not `terraform-aws-modules`); dev+prod = two region stacks (us-east-1 / us-west-2 via tfvars)
- ✅ S3 lockfile (`use_lockfile`) — DynamoDB locking deprecated
- ✅ Single repo now; service folders mirror future GitLab projects (mechanical split later)
- ✅ 24-Aug: service rename (user→auth, catalog→product, order→payment, cart→notification); JRE runtime (785→488MB, -38%); tag chain = VERSION → git tag → SHA → latest (fallback only)

