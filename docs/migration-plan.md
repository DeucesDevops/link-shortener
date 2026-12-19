# Migration plan: EC2 to Fargate and RDS (week 6)

## Target
ECS Fargate behind an Application Load Balancer, PostgreSQL on RDS, all in Terraform.

## Steps
1. Apply `infra/envs/dev` with the current image. The new stack runs alongside the old server.
2. Smoke test the new stack on its load balancer address.
3. Put the old app into maintenance mode (stop writes).
4. Run `scripts/migrate-db.sh` and check the row counts match.
5. Route 53 weighted records: 90% old / 10% new for 15 minutes, watch errors.
6. 0% old / 100% new.
7. Stop the EC2 server. Keep a snapshot for 7 days, then `terraform destroy` in `infra/imported`.

## Rollback
Until step 7: set the Route 53 weights back to 100% old. The old database still has all data up to step 3.

## Results (fill in)
| Measure | Value |
| --- | --- |
| Downtime (writes paused) | |
| Rows migrated | |
| Cutover date | |
| Issues found | |
