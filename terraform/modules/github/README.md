# GitHub organization teams

This module manages organization teams and memberships in a separate Terraform state.

Export a GitHub organization-admin token before running Terraform:

```bash
export GITHUB_TOKEN="github_pat_..."
```

Initialize and apply:

```bash
terraform -chdir=homelab-infra/github init
terraform -chdir=homelab-infra/github plan
terraform -chdir=homelab-infra/github apply
```

Configure members and roles through `team_memberships` in `terraform.tfvars`.
