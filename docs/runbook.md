# Runbook: link shortener

## Deploy
Merge to main. CI builds, scans, signs and deploys dev, then waits for your approval for prod.

## Roll back
Actions > rollback > Run workflow > choose the environment and an earlier commit SHA.
ECS also rolls back by itself if new tasks keep failing (deployment circuit breaker).

## 5xx-errors
1. CloudWatch Logs > `/ecs/link-shortener-<env>`: filter `{ $.level = "ERROR" }`.
2. Database errors: check the rds-cpu-high alarm and RDS > Connectivity.
3. Started after a deploy? Roll back, then investigate.

## unhealthy-targets
1. ECS > cluster > service > Events: look for failed health checks or tasks stopping.
2. A stopped task's "Stopped reason" says why (out of memory, failed to pull image, secret not found).
3. `/health` returns 503 when the database is unreachable.

## slow-responses
1. Check app CPU and memory on the dashboard. Autoscaling adds tasks above 60% CPU.
2. Check database CPU and connections.

## ecs-cpu-high
Autoscaling should handle it. If it's at max tasks, raise `max_count` or the task size.

## rds-cpu-high
Look for a missing index or a traffic spike. Scale the instance class in the tfvars if it persists.

## app-errors
Same as 5xx-errors, but these are errors the app logged even when requests succeeded.

## Drift alert
Someone changed a resource in the console. Run `terraform plan` locally to see what,
then either put the change into code or apply to undo it.
