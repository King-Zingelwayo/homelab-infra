locals {
  cloudflare_hostname_prefix = "homelab"
  tunnel_name                = "k8s-homelab"

  k8s_hostname     = var.cloudflare_enabled ? "kubernetes.${var.cloudflare_domain}" : ""
  grafana_hostname = var.cloudflare_enabled ? "grafana.${var.cloudflare_domain}" : ""
  argocd_hostname  = var.cloudflare_enabled ? "argocd.${var.cloudflare_domain}" : ""
  reclaim_hostname = var.cloudflare_enabled ? "reclaim.${var.cloudflare_domain}" : ""
  apps_hostname    = var.cloudflare_enabled ? "apps.${var.cloudflare_domain}" : ""
  snake_hostname   = var.cloudflare_enabled ? "snake.${var.cloudflare_domain}" : ""

  web_hostnames = var.cloudflare_enabled ? [
    local.grafana_hostname,
    local.argocd_hostname,
    local.reclaim_hostname,
    local.apps_hostname,
  ] : []

  public_hostnames = var.cloudflare_enabled ? concat([local.k8s_hostname], local.web_hostnames, [local.snake_hostname]) : []
}

resource "random_id" "tunnel_secret" {
  count       = var.cloudflare_enabled ? 1 : 0
  byte_length = 32
}

resource "cloudflare_zero_trust_organization" "homelab" {
  count       = var.cloudflare_enabled ? 1 : 0
  account_id  = var.cloudflare_account_id
  name        = "Homelab"
  auth_domain = "${var.cloudflare_team_name}.cloudflareaccess.com"

  allow_authenticate_via_warp = true
  auto_redirect_to_identity   = false
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "homelab" {
  count         = var.cloudflare_enabled ? 1 : 0
  account_id    = var.cloudflare_account_id
  name          = local.tunnel_name
  config_src    = "cloudflare"
  tunnel_secret = random_id.tunnel_secret[0].b64_std
}

resource "cloudflare_zero_trust_device_default_profile" "homelab" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id

  tunnel_protocol = "wireguard"
  auto_connect    = 1
  switch_locked   = false

  include = [
    { address = "192.168.100.0/24", description = "Homelab nodes" },
    { address = "10.244.0.0/22", description = "Homelab pods" },
    { address = "10.96.0.0/12", description = "Homelab services" },
  ]
}

resource "cloudflare_zero_trust_device_default_profile_local_domain_fallback" "homelab" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id

  domains = [
    {
      suffix      = "lab"
      dns_server  = ["10.96.0.10"]
      description = "Homelab internal .lab domains"
    },
    {
      suffix      = "svc.cluster.local"
      dns_server  = ["10.96.0.10"]
      description = "Kubernetes service DNS"
    },
    {
      suffix      = "cluster.local"
      dns_server  = ["10.96.0.10"]
      description = "Kubernetes cluster DNS"
    },
  ]
}

resource "cloudflare_zero_trust_tunnel_cloudflared_route" "nodes" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.homelab[0].id
  network    = "192.168.100.0/24"
  comment    = "Homelab node network"
}

resource "cloudflare_zero_trust_tunnel_cloudflared_route" "pods" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.homelab[0].id
  network    = "10.244.0.0/22"
  comment    = "Homelab pod network"
}

resource "cloudflare_zero_trust_tunnel_cloudflared_route" "services" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.homelab[0].id
  network    = "10.96.0.0/12"
  comment    = "Homelab service network"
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
        service  = "tcp://192.168.100.10:7555"
      },
      {
        hostname = local.grafana_hostname
        service  = "http://kube-prometheus-stack-grafana.monitoring.svc.cluster.local:80"
      },
      {
        hostname = local.argocd_hostname
        service  = "https://argocd-server.argocd.svc.cluster.local:443"
        origin_request = {
          no_tls_verify = true
        }
      },
      {
        hostname = local.reclaim_hostname
        service  = "http://reclaim-aws-nukeui.reclaim-nuke.svc.cluster.local:80"
      },
      {
        hostname = local.apps_hostname
        service  = "http://podinfo.demo.svc.cluster.local:9898"
      },
      {
        hostname = local.snake_hostname
        service  = "http://snake.demo.svc.cluster.local:8080"
      }
    ], [{ service = "http_status:404" }])
  }
}

resource "cloudflare_zone" "homelab" {
  count = var.cloudflare_enabled ? 1 : 0

  account = {
    id = var.cloudflare_account_id
  }
  name = var.cloudflare_domain
  type = "full"
}

resource "cloudflare_dns_record" "tunnel" {
  for_each = toset(local.public_hostnames)

  zone_id = cloudflare_zone.homelab[0].id
  name    = each.value
  type    = "CNAME"
  content = "${cloudflare_zero_trust_tunnel_cloudflared.homelab[0].id}.cfargotunnel.com"
  proxied = true
  ttl     = 1
}

resource "cloudflare_zero_trust_access_policy" "homelab" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  name       = "Allow homelab identities"
  decision   = "allow"

  include = [for email in var.cloudflare_access_emails : {
    email = {
      email = email
    }
  }]
}

resource "cloudflare_zero_trust_access_application" "web" {
  for_each = var.cloudflare_enabled ? toset(local.web_hostnames) : toset([])

  account_id           = var.cloudflare_account_id
  zone_id              = cloudflare_zone.homelab[0].id
  name                 = "Homelab ${each.key}"
  type                 = "self_hosted"
  domain               = each.key
  destinations         = [{ uri = each.key, type = "public" }]
  session_duration     = "24h"
  app_launcher_visible = true
  allowed_idps         = []

  policies = [{
    id         = cloudflare_zero_trust_access_policy.homelab[0].id
    precedence = 1
  }]
}

resource "cloudflare_zero_trust_access_application" "kubernetes" {
  count = var.cloudflare_enabled ? 1 : 0

  account_id           = var.cloudflare_account_id
  zone_id              = cloudflare_zone.homelab[0].id
  name                 = "Homelab Kubernetes API"
  type                 = "self_hosted"
  domain               = local.k8s_hostname
  destinations         = [{ uri = local.k8s_hostname, type = "public" }]
  session_duration     = "24h"
  app_launcher_visible = false
  allowed_idps         = []

  policies = [{
    id         = cloudflare_zero_trust_access_policy.homelab[0].id
    precedence = 1
  }]
}

resource "cloudflare_origin_ca_certificate" "homelab" {
  count = var.cloudflare_enabled ? 1 : 0

  csr                = tls_cert_request.homelab[0].cert_request_pem
  hostnames          = ["*.${var.cloudflare_domain}", var.cloudflare_domain]
  request_type       = "origin-rsa"
  requested_validity = 5475

  lifecycle {
    ignore_changes = [csr, hostnames]
  }
}

resource "tls_private_key" "homelab" {
  count     = var.cloudflare_enabled ? 1 : 0
  algorithm = "RSA"
  rsa_bits  = 2048

  lifecycle {
    ignore_changes = all
  }
}

resource "tls_cert_request" "homelab" {
  count           = var.cloudflare_enabled ? 1 : 0
  private_key_pem = tls_private_key.homelab[0].private_key_pem

  subject {
    common_name  = var.cloudflare_domain
    organization = "Homelab"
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
    name      = "cloudflare-origin-ca"
    namespace = "cloudflare"
  }

  data = {
    "tls.crt" = cloudflare_origin_ca_certificate.homelab[0].certificate
    "tls.key" = tls_private_key.homelab[0].private_key_pem
  }

  type = "kubernetes.io/tls"
}

data "cloudflare_zero_trust_tunnel_cloudflared_token" "homelab" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.homelab[0].id
}

resource "kubernetes_secret_v1" "cloudflared_tunnel" {
  count = var.cloudflare_enabled ? 1 : 0

  depends_on = [kubernetes_namespace_v1.cloudflare]

  metadata {
    name      = "cloudflared-tunnel"
    namespace = "cloudflare"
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

resource "cloudflare_zero_trust_access_identity_provider" "otp" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  name       = "One-time PIN"
  type       = "onetimepin"
  config     = {}
}

resource "cloudflare_zero_trust_access_identity_provider" "github" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  name       = "GitHub"
  type       = "github"

  config = {
    client_id     = var.github_client_id
    client_secret = var.github_client_secret
  }
}

resource "cloudflare_zero_trust_access_service_token" "warp" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  name       = "WARP enrollment service token"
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
  name       = "WARP device enrollment"
  type       = "warp"

  lifecycle {
    ignore_changes = [name]
  }

  allowed_idps              = [cloudflare_zero_trust_access_identity_provider.otp[0].id]
  auto_redirect_to_identity = true

  policies = [
    {
      id         = cloudflare_zero_trust_access_policy.homelab[0].id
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
  name       = "App Launcher"
  type       = "app_launcher"

  allowed_idps              = [cloudflare_zero_trust_access_identity_provider.otp[0].id]
  auto_redirect_to_identity = false

  policies = [{
    id         = cloudflare_zero_trust_access_policy.homelab[0].id
    precedence = 1
  }]
}
