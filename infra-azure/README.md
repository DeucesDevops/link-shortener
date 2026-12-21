# link-shortener on Azure (project 4)

The same app as `infra/`, on Azure. Each AWS module has an Azure twin:

| AWS (`infra/modules`) | Azure (`infra-azure/modules`) |
| --- | --- |
| network (VPC, subnets, NAT) | network (VNet, delegated subnets, private DNS) |
| alb + ecs-service | container-app (built-in HTTPS ingress, scaling, revisions) |
| rds | postgres (Flexible Server, private only) |
| Secrets Manager | key-vault (RBAC mode, read by managed identity) |
| ECS task role | user-assigned managed identity |
| ECR (shared account) | ACR (shared subscription, from azure-landing-zone) |
| monitoring (CloudWatch, SNS) | monitoring (Log Analytics, action group, metric alert) |
| GitHub OIDC role | Entra ID app with a federated credential |

## Before the first run

1. `azure-landing-zone` is applied: state storage account, shared ACR, and the
   link-shortener deploy identity with a federated credential for
   `repo:<owner>/link-shortener:environment:azure-dev`.
2. In GitHub, create the environment **azure-dev** with these variables:
   `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, `ACR_LOGIN_SERVER`,
   `ACR_ID`, `TFSTATE_RESOURCE_GROUP`, `TFSTATE_STORAGE_ACCOUNT`.
3. Put your email in `envs/dev/dev.tfvars`.

## Deploy

Actions → **deploy-azure** → Run workflow. After the first run, copy the `url` output into
`base_url` in `dev.tfvars` and run it again so short links use the real address.

## Cost and clean-up

Container Apps scale to zero in dev, so the app costs almost nothing when idle. PostgreSQL
B1ms is the main cost (roughly £12–15 a month). Tear down when you're done for the week:

```bash
cd infra-azure/envs/dev
terraform destroy -var-file=dev.tfvars -var image_tag=x -var acr_login_server=x -var acr_id=x
```
