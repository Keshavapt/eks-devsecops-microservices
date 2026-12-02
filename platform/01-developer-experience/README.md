# 01 — Developer Experience (DevEx) & Service Catalogs

> **Building the Platform as a Product for Application Engineers**

---

## 🎯 The Problem This Solves

In most organizations, spinning up a new microservice is painful:
* Developers manually copy-paste an existing repository, inheriting deprecated configurations and outdated dependencies.
* No central index exists to answer: *Who owns this service? Where are its API docs? Which on-call team responds to alerts?*
* Health check endpoints and Dockerfiles are written inconsistently, breaking standard load balancing and CI pipelines.

---

## 🏛️ Architectural Concepts & Solution Design

```
┌─────────────────────────────────────────────────────────────┐
│                    BACKSTAGE / IDP PORTAL                   │
│                                                             │
│   ┌───────────────────────────┐ ┌─────────────────────────┐ │
│   │ Software Catalog          │ │ Golden Path Scaffolder  │ │
│   │ • Component: catalog-info │ │ • Standard Health Check │ │
│   │ • Owner: Checkout Squad   │ │ • Minimal Dockerfile    │ │
│   │ • Links: Docs, Dashboards │ │ • Pre-configured CI     │ │
│   └───────────────────────────┘ └─────────────────────────┘ │
│                                                             │
│   ┌─────────────────────────────────────────────────────┐   │
│   │ Service Readiness Scorecard                         │   │
│   │ • Bronze: Scaffolding Complete                      │   │
│   │ • Silver: CI/CD & Test Automation Active            │   │
│   │ • Gold: Prod-Ready (SLOs, Runbooks, Signed Images)  │   │
│   └─────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
```

---

## 📁 Module Artifacts

1. **[`catalog-info.yaml`](catalog-info.yaml)**:
   * Standardized Backstage component definition.
   * Encodes service ownership, system hierarchy (`e-commerce-core`), dependencies, and links to Grafana, ArgoCD, and PagerDuty.
2. **[`scorecards/service-readiness-scorecard.md`](scorecards/service-readiness-scorecard.md)**:
   * Production readiness maturity matrix across Ownership, Observability, Security, and Reliability.

---

## 💡 Practical Learning Exercises

1. **Exercise 1 · Define Service Boundaries**:
   * Inspect [`catalog-info.yaml`](catalog-info.yaml). Identify the consumed APIs and resource dependencies (`postgres-order-db`, `redis-session-cache`).
   * *Question*: If the `redis-session-cache` fails, does the catalog clearly state who is responsible for the upstream service?
2. **Exercise 2 · Audit a Service with the Scorecard**:
   * Review [`scorecards/service-readiness-scorecard.md`](scorecards/service-readiness-scorecard.md).
   * Evaluate a sample service against the Gold tier criteria. What must be added before deploying to production?

---

## ⚠️ Failure Modes & How the Platform Prevents Them

* **Orphan Services**: When engineers leave the company, services without clear owners become security liabilities. *Prevention: Catalog enforcement requires an active group owner.*
* **Snowflake Deployments**: Inconsistent port numbers or missing health probes causing load balancers to drop traffic. *Prevention: Standardized Golden Path templates.*
