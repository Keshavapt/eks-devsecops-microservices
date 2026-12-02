# 03 — Kubernetes Platform Foundations

> **Deterministic Multi-Tenancy, Zero-Trust Networking, and Workload Hardening**

---

## 🎯 The Problem This Solves

When multiple engineering teams share a physical Kubernetes cluster without platform baselines:
* **Noisy Neighbors**: One team's memory leak can cause OOMKilled panics on unrelated services running on the same node.
* **Flat Network Exposure**: Any compromised container can scan internal IP ranges and reach internal databases across namespaces.
* **Outage During Maintenance**: When a node is drained for OS/K8s version upgrades, services without disruption budgets go offline simultaneously.

---

## 🏛️ Architectural Concepts & Solution Design

```
┌─────────────────────────────────────────────────────────────┐
│                    KUBERNETES TENANT (NAMESPACE)            │
│                                                             │
│   ┌─────────────────────────────────────────────────────┐   │
│   │ Resource Boundaries                                 │   │
│   │ • ResourceQuota: Max 8 CPU, 16Gi RAM per namespace   │   │
│   │ • LimitRange: Injects default 100m CPU / 128Mi RAM  │   │
│   └─────────────────────────────────────────────────────┘   │
│                                                             │
│   ┌─────────────────────────────────────────────────────┐   │
│   │ Zero-Trust Security Perimeter                       │   │
│   │ • Default-Deny: Ingress & Egress blocked by default │   │
│   │ • Whitelist: Ingress-Nginx ──► App ──► PostgreSQL   │   │
│   └─────────────────────────────────────────────────────┘   │
│                                                             │
│   ┌─────────────────────────────────────────────────────┐   │
│   │ Workload Resilience Standards                       │   │
│   │ • PodDisruptionBudget (PDB): minAvailable: 1        │   │
│   │ • PodAntiAffinity: Spread across Availability Zones │   │
│   │ • SecurityContext: runAsNonRoot, readOnlyRootFS     │   │
│   └─────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
```

---

## 📁 Module Artifacts

1. **[`tenancy/namespace-quota-limits.yaml`](tenancy/namespace-quota-limits.yaml)**:
   * Defines a restricted tenant namespace (`team-checkout`), hard CPU/memory ceilings (`ResourceQuota`), and default container constraints (`LimitRange`).
2. **[`security/default-deny-networkpolicy.yaml`](security/default-deny-networkpolicy.yaml)**:
   * Enforces zero-trust isolation: blocks all inbound/outbound packets, then explicitly permits CoreDNS lookups, Ingress controller traffic, and database connections.
3. **[`workloads/workload-best-practice-standard.yaml`](workloads/workload-best-practice-standard.yaml)**:
   * Production workload standard containing a `PodDisruptionBudget`, Multi-AZ `podAntiAffinity`, and hardened `securityContext`.

---

## 💡 Practical Learning Exercises

1. **Exercise 1 · Analyze Multi-AZ Pod Spreading**:
   * Inspect the `podAntiAffinity` block in [`workloads/workload-best-practice-standard.yaml`](workloads/workload-best-practice-standard.yaml).
   * *Question*: Why is `topologyKey: "topology.kubernetes.io/zone"` used instead of `kubernetes.io/hostname`?
2. **Exercise 2 · Trace Network Policy Rules**:
   * Study the egress rules in [`security/default-deny-networkpolicy.yaml`](security/default-deny-networkpolicy.yaml).
   * *Question*: If an application tries to send logs directly to a public Elasticsearch on the internet, which rule blocks it?

---

## ⚠️ Failure Modes & How the Platform Prevents Them

* **Cluster Starvation**: A runaway batch job consumes all node memory. *Prevention: ResourceQuotas enforce an absolute limit per namespace.*
* **Rolling Upgrade Downtime**: Upgrades drain all pods of a service at once. *Prevention: PodDisruptionBudgets guarantee at least 1 replica remains available.*
