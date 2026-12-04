resource "random_id" "tunnel_secret" {
  count       = var.cloudflare_enabled ? 1 : 0
  byte_length = var.tunnel_secret_bytes
}

resource "cloudflare_zero_trust_organization" "homelab" {
  count       = var.cloudflare_enabled ? 1 : 0
  account_id  = var.cloudflare_account_id
  name        = var.organization_name
  auth_domain = "${var.cloudflare_team_name}.cloudflareaccess.com"

  allow_authenticate_via_warp = true
  auto_redirect_to_identity   = false
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "homelab" {
  count         = var.cloudflare_enabled ? 1 : 0
  account_id    = var.cloudflare_account_id
  name          = var.tunnel_name
  config_src    = "cloudflare"
  tunnel_secret = random_id.tunnel_secret[0].b64_std
}

resource "cloudflare_zero_trust_device_default_profile" "homelab" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id

  tunnel_protocol = "wireguard"
  auto_connect    = 1
  switch_locked   = false

  include = [for route in var.warp_include_routes : {
    address     = route.address
    description = route.description
  }]
}

resource "cloudflare_zero_trust_device_default_profile_local_domain_fallback" "homelab" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id

  domains = [for domain in var.dns_fallback_domains : {
    suffix      = domain.suffix
    dns_server  = domain.dns_server
    description = domain.description
  }]
}

resource "cloudflare_zero_trust_tunnel_cloudflared_route" "nodes" {
  for_each   = var.cloudflare_enabled ? { for route in var.node_network_routes : route.network => route } : {}
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.homelab[0].id
  network    = each.value.network
  comment    = each.value.comment
}

resource "cloudflare_zero_trust_tunnel_cloudflared_route" "pods" {
  for_each   = var.cloudflare_enabled ? { for route in var.pod_network_routes : route.network => route } : {}
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.homelab[0].id
  network    = each.value.network
  comment    = each.value.comment
}

resource "cloudflare_zero_trust_tunnel_cloudflared_route" "services" {
  for_each   = var.cloudflare_enabled ? { for route in var.service_network_routes : route.network => route } : {}
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.homelab[0].id
  network    = each.value.network
  comment    = each.value.comment
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "homelab" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.homelab[0].id

  config = {
    warp_routing = {
      enabled = true
    }
    ingress = concat([
      {
        hostname = local.k8s_hostname
        service  = var.kubernetes_ingress
      },
      {
        hostname = local.grafana_hostname
        service  = var.ingress_services["grafana"]
      },
      {
        hostname = local.argocd_hostname
        service  = var.ingress_services["argocd"]
        origin_request = {
          no_tls_verify = true
        }
      },
      {
        hostname = local.reclaim_hostname
        service  = var.ingress_services["reclaim"]
      },
      {
        hostname = local.games_hostname
        service  = var.ingress_services["games"]
      },
    ], [{ service = "http_status:404" }])
  }
}

resource "cloudflare_zone" "homelab" {
  count = var.cloudflare_enabled ? 1 : 0

  account = {
    id = var.cloudflare_account_id
  }
  name = var.cloudflare_domain
  type = var.zone_type
}

resource "cloudflare_dns_record" "tunnel" {
  for_each = toset(local.public_hostnames)

  zone_id = cloudflare_zone.homelab[0].id
  name    = each.value
  type    = "CNAME"
  content = "${cloudflare_zero_trust_tunnel_cloudflared.homelab[0].id}.cfargotunnel.com"
  proxied = true
  ttl     = var.dns_ttl
}

resource "cloudflare_zero_trust_access_policy" "platform_admins" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  name       = var.github_team_policy_names["platform_admins"]
  decision   = "allow"

  include = [{
    github_organization = {
      identity_provider_id = cloudflare_zero_trust_access_identity_provider.github[0].id
      name                 = var.github_organization
      team                 = var.github_team_names["platform_admins"]
    }
  }]
}

resource "cloudflare_zero_trust_access_policy" "developers" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  name       = var.github_team_policy_names["developers"]
  decision   = "allow"

  include = [{
    github_organization = {
      identity_provider_id = cloudflare_zero_trust_access_identity_provider.github[0].id
      name                 = var.github_organization
      team                 = var.github_team_names["developers"]
    }
  }]
}

resource "cloudflare_zero_trust_access_policy" "auditors" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  name       = var.github_team_policy_names["auditors"]
  decision   = "allow"

  include = [{
    github_organization = {
      identity_provider_id = cloudflare_zero_trust_access_identity_provider.github[0].id
      name                 = var.github_organization
      team                 = var.github_team_names["auditors"]
    }
  }]
}

resource "cloudflare_zero_trust_access_application" "web" {
  for_each = var.cloudflare_enabled ? toset(local.web_hostnames) : toset([])

  account_id           = var.cloudflare_account_id
  zone_id              = cloudflare_zone.homelab[0].id
  name                 = "${var.access_application_names["web"]} ${each.key}"
  type                 = "self_hosted"
  domain               = each.key
  destinations         = [{ uri = each.key, type = "public" }]
  session_duration     = var.access_application_session_duration["web"]
  app_launcher_visible = true
  allowed_idps = [
    cloudflare_zero_trust_access_identity_provider.github[0].id,
  ]

  policies = each.key == local.grafana_hostname ? [
    {
      id         = cloudflare_zero_trust_access_policy.platform_admins[0].id
      precedence = 1
    },
    {
      id         = cloudflare_zero_trust_access_policy.developers[0].id
      precedence = 2
    },
    {
      id         = cloudflare_zero_trust_access_policy.auditors[0].id
      precedence = 3
    },
    ] : [
    {
      id         = cloudflare_zero_trust_access_policy.platform_admins[0].id
      precedence = 1
    },
  ]
}

resource "cloudflare_zero_trust_access_application" "kubernetes" {
  count = var.cloudflare_enabled ? 1 : 0

  account_id           = var.cloudflare_account_id
  zone_id              = cloudflare_zone.homelab[0].id
  name                 = var.access_application_names["kubernetes"]
  type                 = "self_hosted"
  domain               = local.k8s_hostname
  destinations         = [{ uri = local.k8s_hostname, type = "public" }]
  session_duration     = var.access_application_session_duration["kubernetes"]
  app_launcher_visible = false
  allowed_idps = [
    cloudflare_zero_trust_access_identity_provider.github[0].id,
  ]

  policies = [
    {
      id         = cloudflare_zero_trust_access_policy.platform_admins[0].id
      precedence = 1
    },
  ]
}

resource "cloudflare_origin_ca_certificate" "homelab" {
  count = var.cloudflare_enabled ? 1 : 0

  csr                = tls_cert_request.homelab[0].cert_request_pem
  hostnames          = ["*.${var.cloudflare_domain}", var.cloudflare_domain]
  request_type       = "origin-rsa"
  requested_validity = var.certificate_requested_validity

  lifecycle {
    ignore_changes = [csr, hostnames]
  }
}

resource "tls_private_key" "homelab" {
  count     = var.cloudflare_enabled ? 1 : 0
  algorithm = "RSA"
  rsa_bits  = var.rsa_bits

  lifecycle {
    ignore_changes = all
  }
}

resource "tls_cert_request" "homelab" {
  count           = var.cloudflare_enabled ? 1 : 0
  private_key_pem = tls_private_key.homelab[0].private_key_pem

  subject {
    common_name  = var.cloudflare_domain
    organization = var.certificate_organization
  }

  dns_names = [var.cloudflare_domain, "*.${var.cloudflare_domain}"]

  lifecycle {
    ignore_changes = all
  }
}

resource "kubernetes_secret_v1" "origin_ca" {
  count = var.cloudflare_enabled ? 1 : 0

  depends_on = [kubernetes_namespace_v1.cloudflare]

  metadata {
    name      = var.cloudflare_secret_name
    namespace = var.kubernetes_namespace
  }

  data = {
    "tls.crt" = cloudflare_origin_ca_certificate.homelab[0].certificate
    "tls.key" = tls_private_key.homelab[0].private_key_pem
  }

  type = "kubernetes.io/tls"
}

resource "kubernetes_secret_v1" "cloudflared_tunnel" {
  count = var.cloudflare_enabled ? 1 : 0

  depends_on = [kubernetes_namespace_v1.cloudflare]

  metadata {
    name      = var.tunnel_secret_name
    namespace = var.kubernetes_namespace
  }

  data = {
    token = data.cloudflare_zero_trust_tunnel_cloudflared_token.homelab[0].token
  }

  type = "Opaque"
}

resource "kubernetes_namespace_v1" "cloudflare" {
  count = var.cloudflare_enabled ? 1 : 0

  metadata {
    name = "cloudflare"
  }
}

resource "cloudflare_zero_trust_access_identity_provider" "github" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  name       = var.github_identity_provider_name
  type       = "github"

  config = {
    client_id     = var.github_client_id
    client_secret = var.github_client_secret
  }
}

resource "cloudflare_zero_trust_access_service_token" "warp" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  name       = var.warp_service_token_name
}

resource "cloudflare_zero_trust_access_policy" "warp_service_token" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  name       = "Allow WARP service token"
  decision   = "non_identity"

  include = [{
    service_token = {
      token_id = cloudflare_zero_trust_access_service_token.warp[0].id
    }
  }]
}

resource "cloudflare_zero_trust_access_application" "warp_enrollment" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  name       = var.access_application_names["warp_enrollment"]
  type       = "warp"

  lifecycle {
    ignore_changes = [name]
  }

  allowed_idps              = [cloudflare_zero_trust_access_identity_provider.github[0].id]
  auto_redirect_to_identity = true

  policies = [
    {
      id         = cloudflare_zero_trust_access_policy.platform_admins[0].id
      precedence = 1
    },
    {
      id         = cloudflare_zero_trust_access_policy.warp_service_token[0].id
      precedence = 2
    }
  ]
}

resource "cloudflare_zero_trust_access_application" "app_launcher" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  name       = var.access_application_names["app_launcher"]
  type       = "app_launcher"

  allowed_idps = [
    cloudflare_zero_trust_access_identity_provider.github[0].id,
  ]
  auto_redirect_to_identity = false

  policies = [
    {
      id         = cloudflare_zero_trust_access_policy.platform_admins[0].id
      precedence = 1
    },
    {
      id         = cloudflare_zero_trust_access_policy.developers[0].id
      precedence = 2
    },
    {
      id         = cloudflare_zero_trust_access_policy.auditors[0].id
      precedence = 3
    },
  ]
}

resource "cloudflare_zero_trust_access_application" "github_app" {
  count = var.cloudflare_enabled ? 1 : 0

  account_id           = var.cloudflare_account_id
  zone_id              = cloudflare_zone.homelab[0].id
  name                 = var.access_application_names["github"]
  type                 = "self_hosted"
  domain               = var.github_app_domain
  destinations         = [{ uri = var.github_app_destination, type = "public" }]
  session_duration     = var.session_duration
  app_launcher_visible = true
  allowed_idps = [
    cloudflare_zero_trust_access_identity_provider.github[0].id,
  ]

  policies = [{
    id         = cloudflare_zero_trust_access_policy.platform_admins[0].id
    precedence = 1
  }]
}
