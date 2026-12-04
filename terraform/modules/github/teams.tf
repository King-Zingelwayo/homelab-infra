resource "github_team" "teams" {
  for_each = var.teams

  name        = each.value.name
  description = each.value.description
  privacy     = each.value.privacy
}

resource "github_team_membership" "memberships" {
  for_each = merge([
    for membership_key, membership in var.team_memberships : {
      for username in membership.usernames :
      "${membership_key}-${username}" => {
        team_key = membership.team_key
        username = username
        role     = membership.role
      }
    }
  ]...)

  team_id  = github_team.teams[each.value.team_key].id
  username = each.value.username
  role     = each.value.role
}
