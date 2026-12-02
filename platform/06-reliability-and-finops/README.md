# 06 — Reliability, FinOps & Cloud Autoscaling

> **Just-in-Time Compute Scaling, FinOps Cost Attribution, and Disaster Recovery**

---

## 🎯 The Problem This Solves

Cloud infrastructure costs often spiral out of control while reliability suffers:
* **Over-Provisioned Static Clusters**: Paying for 24/7 peak compute capacity during idle weekend and nighttime hours.
* **Unallocated Cloud Spend**: Finance receives a \$50,000 monthly AWS bill with zero visibility into which team or service incurred the cost.
* **Unvalidated Backups**: Backups are configured but never tested, leading to total data loss when a disaster occurs.

---

## 🏛️ Architectural Concepts & Solution Design

```
┌─────────────────────────────────────────────────────────────┐
│                    KARPENTER DYNAMIC SCALING                │
│                                                             │
│   Pending Pod (Demands 2 CPU, 4Gi RAM)                      │
│        │                                                    │
│        ▼                                                    │
│   Karpenter NodePool Evaluates:                             │
│   • Available spot / on-demand capacity                     │
│   • Cheapest suitable instance family (c, m, r, arm64)      │
│   • Provisions node in <45 seconds                          │
│   • Auto-consolidates / terminates nodes when underutilized │
└─────────────────────────────────────────────────────────────┘
                               ▲
                               │
┌──────────────────────────────┴──────────────────────────────┐
│                    FINOPS COST ATTRIBUTION                  │
│                                                             │
│   Mandatory Pod Labels:                                     │
│   • platform.internal/cost-center: checkout-core            │
│   • platform.internal/environment: prod                     │
│   • platform.internal/owner: team-checkout@company.com      │
│        │                                                    │
│        ▼                                                    │
│   Kubecost & Cloud Billing Chargeback Reports per Team      │
└─────────────────────────────────────────────────────────────┘
```

---

## 📁 Module Artifacts

1. **[`autoscaling/karpenter-nodepool.yaml`](autoscaling/karpenter-nodepool.yaml)**:
   * Defines a Karpenter `NodePool` configured for both AMD64 and ARM64 architecture, dynamic spot/on-demand capacity, and aggressive `WhenUnderutilized` auto-consolidation.
2. **[`finops/cost-allocation-labeling.yaml`](finops/cost-allocation-labeling.yaml)**:
   * Establishes the organization-wide labeling standard required for Kubecost allocation and cloud budget chargebacks.

---

## 💡 Practical Learning Exercises

1. **Exercise 1 · Karpenter vs. Legacy Cluster Autoscaler**:
   * Inspect [`autoscaling/karpenter-nodepool.yaml`](autoscaling/karpenter-nodepool.yaml).
   * *Question*: Why does specifying multiple instance categories (`c`, `m`, `r`) and architectures (`amd64`, `arm64`) prevent spot instance stock-out interruptions?
2. **Exercise 2 · FinOps Cost Tagging Drill**:
   * Review [`finops/cost-allocation-labeling.yaml`](finops/cost-allocation-labeling.yaml).
   * *Question*: If a developer forgets to label their namespace with `cost-center`, how could Kyverno admission policies be used to enforce it?

---

## ⚠️ Failure Modes & How the Platform Prevents Them

* **Spot Instance Eviction**: AWS reclaims spot capacity during market surges. *Prevention: Karpenter listens to AWS SQS termination notices and gracefully drains pods before node termination.*
* **Unbudgeted Cloud Spikes**: Memory-hungry jobs scale compute infinitely. *Prevention: ResourceQuotas set hard namespace ceilings and Karpenter limits set maximum cluster CPU/RAM.*
