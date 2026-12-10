# Architecture

## System diagram

```
                                   ┌─────────────────────────────────────────┐
                                   │              GITHUB REPO                 │
  Dev pushes code ───────────────▶ │  01-ci.yml (matrix: py3.11/3.12)          │
                                   │  02-codeql.yml (security scan)            │
                     PR (infra/*) ▶│  04-terraform-plan.yml                    │
                                   │   OIDC(read) → plan → cost-guardrail →    │
                                   │   PR comment                              │
                     merge main ──▶│  05-terraform-apply.yml                   │
                                   │   environment:production (human approval) │
                     tag v* ──────▶│  09-release.yml                           │
                                   │   → 03-docker-build-push.yml (reusable)   │
                                   │   → 06-deploy-service.yml (reusable)       │
                                   └────────────────────────────────────┼──────┘
                                                                        ▼
   ┌───────────────────────────────────── AWS ACCOUNT ─────────────────────────────┐
   │  IAM OIDC Provider → 3 scoped roles (plan/apply/deploy)                       │
   │  ECR → ECS Fargate (1 task) ◀ ALB ◀ Internet                                  │
   │  RDS Postgres ◀ SSM Parameter Store (DB creds, written by Terraform)          │
   │  CloudWatch Logs/Alarms → SNS → email                                        │
   └────────────────────────────────────────────────────────────────────────────────┘

   Independent loops: 07-drift-detection.yml (nightly) · 08-rollback.yml (on-demand) ·
   12-manual-teardown.yml (on-demand, double-confirmed)
```

## Why GitHub Actions as the control plane, not a dedicated CI tool

A dedicated CD tool (Argo CD, Spinnaker) is the right call at a scale where you're deploying
dozens of services across multiple clusters. For one service, GitHub Actions already has every
primitive needed to build a real governance layer: reusable workflows for DRY build/deploy logic,
Environments for human approval gates, native OIDC federation for credential-free cloud access,
and `workflow_dispatch`/`schedule` triggers for on-demand and scheduled operations. Introducing a
second system here would be complexity without a corresponding capability gain.

## Security model

| Boundary | Mechanism |
|---|---|
| No static AWS credentials anywhere | GitHub OIDC → `sts:AssumeRoleWithWebIdentity`, scoped per-role by the token's `sub` claim |
| Read vs. write separation | `plan` role: `ReadOnlyAccess` only. `apply` role: scoped write, gated behind the `production` GitHub Environment's required reviewer. `deploy` role: ECS-only, can't touch IAM/network/RDS |
| App runtime vs. CI/CD identity | ECS task role (reads SSM) and execution role (pulls ECR, ships logs) are entirely separate IAM principals from the three GitHub OIDC roles above; a compromised GitHub Actions run and a compromised running container have different blast radii |
| Network | No NAT Gateway; ECS task security group accepts traffic **only** from the ALB's security group, never a public CIDR directly |
| Secrets | DB password is Terraform-generated (`random_password`), written once to SSM as `SecureString`, never appears in any workflow log or Terraform plan output (`sensitive = true` on every relevant output) |

## Design tradeoffs made on purpose

- **Single-AZ RDS, single Fargate task, no autoscaling.** A real production service would run
  Multi-AZ RDS and ≥2 tasks across AZs. This project optimizes for "fully destroyable, near-zero
  idle cost" over high availability, because its purpose is demonstrating CI/CD governance, not
  surviving an AZ outage.
- **`deployment_minimum_healthy_percent = 0` on the ECS service.** Accepts a brief availability
  gap during deploys in exchange for never needing 2x task capacity. A real production service
  would flip this to 100 (or use blue/green via CodeDeploy) and accept the extra cost.
- **SQLite in tests, Postgres in production.** Keeps the CI matrix fast; the tradeoff is explicit
  in `tests/conftest.py`. This doesn't catch Postgres-dialect-specific bugs, and a stricter setup
  would add a real `postgres:16` service container as a second test tier.
- **One IAM "apply" role with broad-but-scoped write access**, rather than one role per AWS
  service. A larger team would likely split this further; for a single-maintainer project, three
  roles (plan/apply/deploy) is the right amount of IAM surface area to reason about.

## What's deliberately NOT in this project, and why

- **Kubernetes**: EKS's control-plane cost alone (~$73/month) and operational overhead aren't
  justified for a single Fargate task; this project is about CI/CD depth, not orchestration depth.
- **Self-hosted ELK or Datadog**: both mean paying for or operating a second always-on,
  resource-hungry service. CloudWatch (AWS-native, pay-per-use) and local-only Prometheus/Grafana
  (via `docker-compose`, zero AWS cost) cover the same learning ground for free.
