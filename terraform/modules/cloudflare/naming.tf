locals {
  k8s_hostname     = var.cloudflare_enabled ? "${var.hostname_prefixes["kubernetes"]}.${var.cloudflare_domain}" : ""
  grafana_hostname = var.cloudflare_enabled ? "${var.hostname_prefixes["grafana"]}.${var.cloudflare_domain}" : ""
  argocd_hostname  = var.cloudflare_enabled ? "${var.hostname_prefixes["argocd"]}.${var.cloudflare_domain}" : ""
  reclaim_hostname = var.cloudflare_enabled ? "${var.hostname_prefixes["reclaim"]}.${var.cloudflare_domain}" : ""
  games_hostname   = var.cloudflare_enabled ? "${var.hostname_prefixes["games"]}.${var.cloudflare_domain}" : ""

  web_hostnames = var.cloudflare_enabled ? [
    local.grafana_hostname,
    local.argocd_hostname,
    local.reclaim_hostname,
  ] : []

  public_hostnames = var.cloudflare_enabled ? concat([local.k8s_hostname], local.web_hostnames, [local.games_hostname]) : []
}
