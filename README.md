# ShipGate

**A GitHub-Actions-native deployment control plane.** A small FastAPI "deployment and incident
ledger" service, deployed to AWS ECS Fargate via Terraform, wrapped in a GitHub Actions pipeline
that handles OIDC-federated AWS auth (zero static credentials), environment-gated production
approvals, automated drift detection, one-command rollback, and a full teardown runbook so it
never silently runs up a bill.

`Python 3.12` · `FastAPI` · `PostgreSQL` · `Docker` · `Terraform` · `GitHub Actions` ·
`AWS (ECS Fargate / RDS / ALB / ECR / IAM OIDC / CloudWatch)` · `Prometheus + Grafana (local)`

## Architecture snapshot

```
GitHub push/PR/tag/schedule
        │
        ▼
.github/workflows/  (12 workflows, 4 composite actions)
  CI → CodeQL → [PR: terraform plan + cost guardrail] → [merge: terraform apply, human-approved]
        │
        ▼ (OIDC, no static keys)
AWS: ECR → ECS Fargate (behind an ALB) → RDS Postgres
        │
        ▼
CloudWatch Logs/Alarms → SNS → email
```

See [`ARCHITECTURE.md`](./ARCHITECTURE.md) for the full diagram, IAM role boundaries, and design
tradeoffs. See the GitHub Actions deep-dive in `shipgate_explanation.md` (generated separately)
for a tool-by-tool breakdown of how every workflow actually works.

## Prerequisites

| Tool | Version | Why |
|---|---|---|
| Docker + Docker Compose | 24+ | local app + Postgres + Prometheus + Grafana |
| Python | 3.11 or 3.12 | matches the CI matrix |
| AWS CLI v2 | 2.15+ | `aws configure` with a profile that has admin access, used **only** for the one-time bootstrap step |
| Terraform CLI | 1.9.x | pinned in `.github/actions/terraform-setup/action.yml` |
| A GitHub repo you own | n/a | OIDC trust policies are scoped to `repo:<org>/<repo>`, so fork this and update `var.github_org_repo` |

Configure your AWS CLI profile once before the bootstrap step:

```
aws configure --profile shipgate-bootstrap
```

## End-to-end local execution walkthrough

1. Copy the env file and start the stack:
   ```
   cp .env.example .env
   ./scripts/local-dev-up.sh
   ```
   Expected output ends with:
   ```
   App:        http://localhost:8000/docs
   Prometheus: http://localhost:9090
   Grafana:    http://localhost:3000  (login: admin / admin)
   ```

2. Confirm the app is healthy:
   ```
   curl http://localhost:8000/health
   ```
   Expected output: `{"status":"healthy"}`

3. Create a deployment record and read it back:
   ```
   curl -X POST http://localhost:8000/deployments \
     -H "Content-Type: application/json" \
     -d '{"image_tag":"local-test","environment":"local","triggered_by":"JesFusion"}'
   curl http://localhost:8000/deployments
   ```
   Expected: a JSON array containing the record you just created, with `"status":"pending"`.

4. Run the real test suite (same command CI runs):
   ```
   docker compose run --rm app pytest
   ```
   Expected: `9 passed`.

5. Open `http://localhost:3000`, confirm the **ShipGate Overview** dashboard auto-loaded under the
   "ShipGate" folder and is already showing request-rate data from the curls above.

6. Tear down the local stack:
   ```
   docker compose down -v
   ```

## End-to-end AWS deployment walkthrough

1. **One-time backend bootstrap** (the only manual step; you can't OIDC your way into creating
   the OIDC provider that OIDC depends on):
   ```
   AWS_PROFILE=shipgate-bootstrap ./scripts/bootstrap-backend.sh
   ```
   Expected output ends with the exact bucket name to paste into `infra/backend.tf`, and a prompt
   to run `terraform init`.

2. Edit `infra/backend.tf` with the bucket name the script printed, then:
   ```
   cd infra
   terraform init
   ```
   Expected: `Terraform has been successfully initialized!`

3. Create a `terraform.tfvars` (not committed; it's in `.gitignore`) with your values:
   ```
   alert_email      = "you@example.com"
   github_org_repo  = "your-github-username/shipgate"
   ```

4. First apply (creates the OIDC provider, roles, network, RDS, ALB, ECS, ECR, everything except
   a real app image, since none has been pushed yet):
   ```
   terraform apply
   ```
   Expected: `Apply complete!` with `ecr_repository_url`, `alb_dns_name`, and three role ARNs in
   the outputs.

5. In your GitHub repo settings, create:
   - **Environment** named `production` with a required reviewer (yourself).
   - **Repository variables**: `TF_PLAN_ROLE_ARN`, `TF_APPLY_ROLE_ARN`, `TF_DEPLOY_ROLE_ARN`
     (from step 4's outputs), `ALERT_EMAIL`, `ECR_REPOSITORY_URL`, `ECR_REPOSITORY_NAME`,
     `ALB_DNS_NAME`, `TFSTATE_BUCKET_NAME`.

6. Push a commit to `main`, confirm `01-ci.yml` and `02-codeql.yml` go green in the Actions tab.

7. Tag a release:
   ```
   git tag v0.1.0 && git push --tags
   ```
   Expected: `09-release.yml` runs, creates a GitHub Release, then chains into
   `03-docker-build-push.yml` and `06-deploy-service.yml`. Watch the **production** environment
   pause for your manual approval before the deploy job proceeds.

8. Verify it's live:
   ```
   curl http://<alb_dns_name from terraform output>/health
   ```
   Expected: `{"status":"healthy"}`.

9. Confirm an email alarm subscription landed in your inbox (SNS confirmation) and confirm it, so
   CloudWatch alarms can actually reach you.

## AWS teardown runbook (run this after every study session, do not skip)

This project deliberately runs an ALB (~$16/month) and an RDS instance (Free-Tier for the first
12 months, ~$12/month after) 24/7 if left up. Tear it down completely in this exact order:

1. **Trigger the automated teardown workflow** (preferred, handles ECR/S3 emptying for you):
   - Go to Actions → **Manual Teardown** → Run workflow.
   - Type exactly `destroy-everything` in the confirmation field.
   - Approve the `production` environment gate when prompted.
   - Expected final log line: `Terraform destroy` completes with `Destroy complete!`.

   **OR, manually, if you need to do it without GitHub Actions:**
   ```
   ECR_REPO_NAME=shipgate-api TFSTATE_BUCKET_NAME=<your bucket> ./scripts/empty-ecr-and-s3.sh
   cd infra && terraform destroy
   ```

2. **Verify zero lingering resources**: run every command below and confirm each returns empty:
   ```
   aws ecs list-clusters --query "clusterArns[?contains(@,'shipgate')]"
   aws ecs list-services --cluster shipgate-cluster 2>&1 | grep -i "ClusterNotFound" || echo "cluster still exists -- investigate"
   aws elbv2 describe-load-balancers --query "LoadBalancers[?contains(LoadBalancerName,'shipgate')]"
   aws rds describe-db-instances --query "DBInstances[?contains(DBInstanceIdentifier,'shipgate')]"
   aws ec2 describe-addresses --query "Addresses[?contains(Tags[?Key=='Project'].Value | [0],'shipgate')]"
   aws ec2 describe-volumes --query "Volumes[?contains(Tags[?Key=='Project'].Value | [0],'shipgate')]"
   ```
   Every one of these should return `[]`. If any does not, that resource is still billing you.
   Delete it manually and re-check.

3. **Confirm CloudWatch Logs retention won't surprise you**: the log group is deleted along with
   the rest of `terraform destroy` (it's a managed resource, not externally retained), so no
   separate action needed, but worth a spot-check:
   ```
   aws logs describe-log-groups --log-group-name-prefix "/ecs/shipgate"
   ```
   Expected: `"logGroups": []`.

4. **The S3 state bucket and DynamoDB lock table from bootstrap are intentionally NOT destroyed**
   by `terraform destroy` (Terraform can't destroy its own backend out from under itself). These
   cost effectively $0 at this scale (a few KB of state + occasional lock-table reads), so it's
   safe to leave them for your next session. If you want them gone too:
   ```
   aws s3 rm s3://<bucket-name> --recursive
   aws s3api delete-bucket --bucket <bucket-name>
   aws dynamodb delete-table --table-name shipgate-tfstate-lock
   ```

You should now be at **$0/month** until you run `terraform apply` again.
