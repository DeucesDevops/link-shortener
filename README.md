# link-shortener

A small FastAPI link shortener, taken from a hand-built EC2 server to a tested, scanned,
signed, monitored deployment on ECS Fargate and RDS. Project 1, weeks 3–8.

```
infra/
  imported/        week 4: the hand-built setup, imported into Terraform
  modules/         network, alb, rds, ecs-service, monitoring
  envs/dev, prod/  one root module per environment
.github/workflows/
  ci.yml           lint, test, scan, build, sign, push, deploy dev then prod
  deploy.yml       terraform apply with a new image tag, then smoke test
  rollback.yml     redeploy an earlier image
  drift-check.yml  daily check for changes made outside Terraform
```

Images live in ECR in the **shared** account (created by `aws-landing-zone/workloads`).
Each environment's Terraform state lives in a bucket in that environment's own account.

## Week 3: build the app

```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements-dev.txt
ruff check . && pytest -q          # tests use SQLite, no database needed
docker compose up --build          # app + PostgreSQL on http://localhost:8000
curl -X POST localhost:8000/links -H 'content-type: application/json' -d '{"url":"https://example.com"}'
```

## Week 4: the messy "before", then import it

1. Sign in to the **dev** account through SSO. In the console, by hand: a VPC, a public subnet,
   an internet gateway, a route table, a security group (SSH from your IP, HTTP from anywhere)
   and a `t3.micro` Amazon Linux 2023 server.
2. SSH in, install Python and PostgreSQL, copy the app over, run it with `systemd`.
3. Fill in `docs/before-state.md`.
4. Put the resource IDs into `infra/imported/imports.tf`, then:
   ```bash
   cd infra/imported
   terraform init
   terraform plan -generate-config-out=generated.tf
   # tidy generated.tf, repeat plan until "No changes", then:
   terraform apply
   ```
5. Run `drift-check` from the Actions tab, change a security group rule in the console, run it again,
   and watch the Slack alert arrive.

## Week 5: container and CI

`Dockerfile` is multi-stage and runs as a non-root user. `ci.yml` lints, tests, builds,
scans with Trivy and, on main, pushes to ECR tagged with the commit SHA.

## Week 6: move to Fargate and RDS

```bash
cd infra/envs/dev
terraform init
terraform apply -var-file=dev.tfvars -var image_tag=<sha> -var ecr_registry=<registry>
```

Then follow `docs/migration-plan.md` and use `scripts/migrate-db.sh` to copy the data.
After this, merges to main deploy dev automatically and prod after your approval.

## Week 7: scan, block and sign

1. Commit a fake AWS key on a branch and watch Gitleaks fail the pull request. Then delete the branch.
2. In `ci.yml`, set Checkov's `soft_fail: false` and fix what it finds.
3. Every pushed image is signed with Cosign; `deploy.yml` refuses images this repo didn't sign.
4. Fill in `docs/security-audit.md`.

## Week 8: monitoring

The `monitoring` module creates a CloudWatch dashboard, six alarms and an SNS topic.
For Slack: AWS Chatbot > Configure new client > Slack, authorise your workspace once,
then set `slack_team_id` and `slack_channel_id` in the tfvars.
Break the app on purpose and fix it using `docs/runbook.md`.

## GitHub settings

Repository variables:

| Name | Value |
| --- | --- |
| `AWS_CI_ROLE_ARN` | `link-shortener-ci` role in the shared account |
| `AWS_DEV_PLAN_ROLE_ARN` | `link-shortener-deploy` role in the dev account |
| `ECR_REGISTRY` | `<shared-account-id>.dkr.ecr.eu-west-2.amazonaws.com` |
| `SHARED_ACCOUNT_ID` | the shared account ID |

Environments (Settings > Environments):

| Environment | Variable `AWS_DEPLOY_ROLE_ARN` | Protection |
| --- | --- | --- |
| `dev` | `link-shortener-deploy` in dev | none |
| `prod` | `link-shortener-deploy` in prod | required reviewer: you |

Secret `SLACK_WEBHOOK_URL`: an incoming webhook for drift alerts.

All the role ARNs come from `terraform output role_arns` in `aws-landing-zone/workloads`.

## Week 9 extra: join the landing zone network

Set `transit_gateway_id` (and `flow_logs_bucket_arn`) in `infra/envs/dev/dev.tfvars` from the
`aws-landing-zone` network outputs and deploy. The VPC attaches to the Transit Gateway, drops its
own NAT gateway, and sends internet traffic through the central egress VPC. Then put the
`transit_gateway_attachment_id` output into `SPOKE_ATTACHMENTS` in `aws-landing-zone`.
Leave both empty to keep the VPC standalone.

## Project 4: the same app on Azure

See [`infra-azure/README.md`](infra-azure/README.md) and the `deploy-azure` workflow.
