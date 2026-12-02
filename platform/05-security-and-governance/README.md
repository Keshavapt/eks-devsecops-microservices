# 05 — Security, Governance & Supply Chain Security

> **Shift-Left Policy as Code, Zero Plaintext Secrets, and Cryptographic Supply Chain Verification**

---

## 🎯 The Problem This Solves

Security is frequently applied as a manual review at the very end of the release cycle:
* **Late-Stage Rejections**: Security teams block releases right before go-live due to unaddressed CVEs or root execution.
* **Secret Leakage**: Plaintext or base64-encoded secrets get accidentally committed to public/internal Git repositories.
* **Supply Chain Vulnerabilities**: Without cryptographic signing, attackers can tamper with registry images or inject malicious packages.

---

## 🏛️ Architectural Concepts & Solution Design

```
┌─────────────────────────────────────────────────────────────┐
│                    POLICY AS CODE (KYVERNO)                 │
│                                                             │
│   Kubernetes API Server ──► Admission Webhook ──► Kyverno   │
│                                  │                          │
│                                  ├── ❌ Privileged Pod?     │
│                                  │   └─► REJECT ADMISSION   │
│                                  │                          │
│                                  ├── ❌ Root Filesystem Writable? │
│                                  │   └─► REJECT ADMISSION   │
│                                  │                          │
│                                  └── ✔ Hardened & Compliant? │
│                                      └─► SCHEDULE POD       │
└─────────────────────────────────────────────────────────────┘
                               ▲
                               │
┌──────────────────────────────┴──────────────────────────────┐
│             EXTERNAL SECRETS OPERATOR (ESO)                 │
│                                                             │
│   AWS Secrets Manager / Vault (Encrypted Cloud Store)       │
│                               │                             │
│                               ▼                             │
│   ExternalSecret CRD ──► In-Memory K8s Secret (Dynamic Sync)│
│                               │                             │
│                               ▼                             │
│   Application Pod receives credentials via environment/mount│
└─────────────────────────────────────────────────────────────┘
```

---

## 📁 Module Artifacts

1. **[`kyverno/disallow-privileged-and-require-ro-rootfs.yaml`](kyverno/disallow-privileged-and-require-ro-rootfs.yaml)**:
   * Declarative `ClusterPolicy` that validates `privileged: false` and `readOnlyRootFilesystem: true` on all pods.
2. **[`secrets/external-secrets-store.yaml`](secrets/external-secrets-store.yaml)**:
   * Integrates AWS Secrets Manager with Kubernetes via `SecretStore` and `ExternalSecret` custom resources.

---

## 💡 Practical Learning Exercises

1. **Exercise 1 · Test Policy Admission Logic**:
   * Inspect the `validate-readonly-root-filesystem` rule in [`kyverno/disallow-privileged-and-require-ro-rootfs.yaml`](kyverno/disallow-privileged-and-require-ro-rootfs.yaml).
   * *Question*: Why is running with a read-only root filesystem a critical defense against malware and reverse-shell exploits?
2. **Exercise 2 · Trace Secret Synchronization**:
   * Study [`secrets/external-secrets-store.yaml`](secrets/external-secrets-store.yaml).
   * *Question*: How often does the `ExternalSecret` refresh credentials from AWS Secrets Manager, and what happens if a database password rotates in the cloud vault?

---

## ⚠️ Failure Modes & How the Platform Prevents Them

* **Container Privilege Escalation**: A compromised application exploits host kernel vulnerabilities. *Prevention: Kyverno blocks all privileged flags before pod creation.*
* **Committed Credentials**: Developers commit API keys in Git. *Prevention: External Secrets Operator decouples credential storage entirely from source repositories.*
