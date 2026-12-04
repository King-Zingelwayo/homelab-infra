variable "cloudflare_enabled" {
  type = bool
}

variable "cloudflare_account_id" {
  type = string
}

variable "cloudflare_domain" {
  type = string
}

variable "cloudflare_team_name" {
  type = string
}

variable "github_client_id" {
  type = string
}

variable "github_client_secret" {
  type      = string
  sensitive = true
}

variable "github_organization" {
  type = string
}

variable "organization_name" {
  type = string
}

variable "tunnel_name" {
  type = string
}

variable "hostname_prefixes" {
  type = map(string)
}

variable "node_network_routes" {
  type = list(object({ network = string, comment = string }))
}

variable "pod_network_routes" {
  type = list(object({ network = string, comment = string }))
}

variable "service_network_routes" {
  type = list(object({ network = string, comment = string }))
}

variable "warp_include_routes" {
  type = list(object({ address = string, description = string }))
}

variable "dns_fallback_domains" {
  type = list(object({ suffix = string, dns_server = list(string), description = string }))
}

variable "ingress_services" {
  type = map(string)
}

variable "kubernetes_ingress" {
  type = string
}

variable "origin_tls_service_prefix" {
  type = string
}

variable "github_team_names" {
  type = map(string)
}

variable "github_team_policy_names" {
  type = map(string)
}

variable "access_application_names" {
  type = map(string)
}

variable "github_identity_provider_name" {
  type = string
}

variable "warp_service_token_name" {
  type = string
}

variable "zone_type" {
  type = string
}

variable "dns_ttl" {
  type = number
}

variable "tunnel_secret_bytes" {
  type = number
}

variable "session_duration" {
  type = string
}

variable "certificate_requested_validity" {
  type = number
}

variable "rsa_bits" {
  type = number
}

variable "certificate_organization" {
  type = string
}

variable "kubernetes_namespace" {
  type = string
}

variable "cloudflare_secret_name" {
  type = string
}

variable "tunnel_secret_name" {
  type = string
}

variable "github_app_destination" {
  type = string
}

variable "github_app_domain" {
  type = string
}

variable "access_application_session_duration" {
  type = map(string)
}
