variable "github_organization" {
  description = "GitHub organization that owns the managed teams."
  type        = string
}

variable "team_maintainers" {
  description = "GitHub usernames added as maintainers of platform-admins."
  type        = list(string)
  default     = []
}

variable "developer_members" {
  description = "GitHub usernames added to the developers team."
  type        = list(string)
  default     = []
}

variable "auditor_members" {
  description = "GitHub usernames added to the auditors team."
  type        = list(string)
  default     = []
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
