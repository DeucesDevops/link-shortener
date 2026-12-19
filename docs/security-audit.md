# Security audit (week 7)

Scope: the link-shortener repository, its container image and its Terraform.
Tools: Gitleaks (secrets), Trivy (image), Checkov (Terraform).

| # | Finding | Tool | Severity | Fix | Status |
| --- | --- | --- | --- | --- | --- |
| 1 | | | | | |

## Changes made
- High and critical findings now fail the pipeline (`soft_fail: false` for Checkov, `exit-code: 1` for Trivy).
- Images are signed with Cosign and verified before every deploy.
- Database credentials live in Secrets Manager, managed and rotated by RDS.

## Accepted risks
List anything you chose not to fix, and why.
