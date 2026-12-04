data "cloudflare_zero_trust_tunnel_cloudflared_token" "homelab" {
  count      = var.cloudflare_enabled ? 1 : 0
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.homelab[0].id
}
