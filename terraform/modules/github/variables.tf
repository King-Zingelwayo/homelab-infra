variable "github_organization" {
  description = "GitHub organization that owns the managed teams."
  type        = string
}

variable "teams" {
  description = "GitHub teams keyed by logical team name."
  type = map(object({
    name        = string
    description = string
    privacy     = string
  }))
}

variable "team_memberships" {
  description = "Team memberships keyed by logical team name."
  type = map(object({
    team_key  = string
    usernames = list(string)
    role      = string
  }))
}
