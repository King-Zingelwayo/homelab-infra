output "team_ids" {
  description = "Terraform IDs for the managed GitHub teams."
  value       = { for team_key, team in github_team.teams : team_key => team.id }
}
