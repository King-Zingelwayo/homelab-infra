module "compute" {
  source = "./modules/compute"

  pool_path          = var.pool_path
  ubuntu_image       = var.ubuntu_image
  ssh_public_key     = var.ssh_public_key
  k8s_minor          = var.k8s_minor
  node_disk_size_gib = var.node_disk_size_gib
  pool_name          = var.pool_name
  network_name       = var.network_name
  network_address    = var.network_address
  network_prefix     = var.network_prefix
  ubuntu_volume_name = var.ubuntu_volume_name
  nodes              = var.nodes
}

module "cloudflare" {
  source = "./modules/cloudflare"

  cloudflare_enabled                  = var.cloudflare_enabled
  cloudflare_account_id               = var.cloudflare_account_id
  cloudflare_domain                   = var.cloudflare_domain
  cloudflare_team_name                = var.cloudflare_team_name
  github_client_id                    = var.github_client_id
  github_client_secret                = var.github_client_secret
  github_organization                 = var.github_organization
  organization_name                   = var.cloudflare_organization_name
  tunnel_name                         = var.cloudflare_tunnel_name
  hostname_prefixes                   = var.cloudflare_hostname_prefixes
  node_network_routes                 = var.cloudflare_node_routes
  pod_network_routes                  = var.cloudflare_pod_routes
  service_network_routes              = var.cloudflare_service_routes
  warp_include_routes                 = var.cloudflare_warp_routes
  dns_fallback_domains                = var.cloudflare_fallback_domains
  ingress_services                    = var.cloudflare_ingress_services
  kubernetes_ingress                  = var.cloudflare_kubernetes_ingress
  origin_tls_service_prefix           = ""
  github_team_names                   = var.github_team_names
  github_team_policy_names            = var.github_team_policy_names
  access_application_names            = var.cloudflare_access_application_names
  access_application_session_duration = var.cloudflare_access_application_session_duration
  github_identity_provider_name       = var.cloudflare_github_identity_provider_name
  warp_service_token_name             = var.cloudflare_warp_service_token_name
  zone_type                           = var.cloudflare_zone_type
  dns_ttl                             = var.cloudflare_dns_ttl
  tunnel_secret_bytes                 = var.cloudflare_tunnel_secret_bytes
  session_duration                    = var.cloudflare_access_application_session_duration["github"]
  certificate_requested_validity      = var.cloudflare_certificate_requested_validity
  rsa_bits                            = var.cloudflare_certificate_rsa_bits
  certificate_organization            = var.cloudflare_certificate_organization
  kubernetes_namespace                = var.cloudflare_kubernetes_namespace
  cloudflare_secret_name              = var.cloudflare_secret_name
  tunnel_secret_name                  = var.cloudflare_tunnel_secret_name
  github_app_destination              = var.cloudflare_github_app_destination
  github_app_domain                   = var.cloudflare_github_app_domain
}

module "github" {
  source = "./modules/github"

  github_organization = var.github_organization
  team_maintainers    = var.github_team_maintainers
  developer_members   = var.github_developer_members
  auditor_members     = var.github_auditor_members
  teams               = var.github_teams
  team_memberships    = var.github_team_memberships
}
