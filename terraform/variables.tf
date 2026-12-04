variable "pool_path" {
  description = "Existing host directory for VM disks. It must be accessible to libvirt/AppArmor."
  type        = string
}

variable "ubuntu_image" {
  description = "Ubuntu 24.04 cloud image URL."
  type        = string
  default     = "https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img"
}

variable "ssh_public_key" {
  description = "Public key installed for the ubuntu user."
  type        = string
}

variable "k8s_minor" {
  description = "Kubernetes minor repository channel, selected in Phase 2."
  type        = string
}

variable "node_disk_size_gib" {
  description = "Virtual capacity of each thin-provisioned qcow2 node disk."
  type        = number
  default     = 50

  validation {
    condition     = var.node_disk_size_gib >= 20
    error_message = "Each node disk must be at least 20 GiB."
  }
}

variable "cloudflare_api_token" {
  description = "Cloudflare API token with Zone, Tunnel, DNS, and Access permissions."
  type        = string
  sensitive   = true
}

variable "cloudflare_account_id" {
  description = "Cloudflare account ID."
  type        = string
  default     = "e97746049d2de2c943bea56b3f754ce8"
}



variable "cloudflare_domain" {
  description = "Base public domain, for example homelab.example.com."
  type        = string
  default     = "essaempire.co.za"
}

variable "kubeconfig_path" {
  description = "Kubeconfig used to create the cloudflared credential Secret."
  type        = string
  default     = "~/.kube/homelab.conf"
}

variable "cloudflare_enabled" {
  description = "Set true after Cloudflare credentials are configured."
  type        = bool
  default     = true
}

variable "cloudflare_team_name" {
  description = "Globally unique Cloudflare Zero Trust team name (used as <team>.cloudflareaccess.com)."
  type        = string
}

variable "github_client_id" {
  description = "GitHub OAuth App client ID for Cloudflare Access."
  type        = string
}

variable "github_client_secret" {
  description = "GitHub OAuth App client secret for Cloudflare Access."
  type        = string
  sensitive   = true
}

variable "github_organization" {
  description = "GitHub organization used for Cloudflare Access team rules."
  type        = string
  default     = "indlovu-homelab"
}

variable "github_team_maintainers" {
  description = "GitHub usernames added as maintainers of platform-admins."
  type        = list(string)
  default     = ["King-Zingelwayo"]
}

variable "github_developer_members" {
  description = "GitHub usernames added to the developers team."
  type        = list(string)
  default     = []
}

variable "github_auditor_members" {
  description = "GitHub usernames added to the auditors team."
  type        = list(string)
  default     = []
}

variable "pool_name" {
  type    = string
  default = "homelab"
}

variable "network_name" {
  type    = string
  default = "homelab"
}

variable "network_address" {
  type    = string
  default = "192.168.100.1"
}

variable "network_prefix" {
  type    = number
  default = 24
}

variable "ubuntu_volume_name" {
  type    = string
  default = "ubuntu-24.04-base.qcow2"
}

variable "nodes" {
  type = map(object({
    ip         = string
    vcpu       = number
    memory_mib = number
  }))
  default = {
    cp-1     = { ip = "192.168.100.10", vcpu = 2, memory_mib = 4096 }
    worker-1 = { ip = "192.168.100.11", vcpu = 3, memory_mib = 6144 }
    worker-2 = { ip = "192.168.100.12", vcpu = 3, memory_mib = 6144 }
  }
}

variable "cloudflare_organization_name" {
  type    = string
  default = "Homelab"
}

variable "cloudflare_tunnel_name" {
  type    = string
  default = "k8s-homelab"
}

variable "cloudflare_hostname_prefixes" {
  type = map(string)
  default = {
    kubernetes = "kubernetes"
    grafana    = "grafana"
    argocd     = "argocd"
    reclaim    = "reclaim"
    games      = "games"
  }
}

variable "cloudflare_node_routes" {
  type = list(object({
    network = string
    comment = string
  }))
  default = [
    { network = "192.168.100.0/24", comment = "Homelab node network" }
  ]
}

variable "cloudflare_pod_routes" {
  type = list(object({
    network = string
    comment = string
  }))
  default = [
    { network = "10.244.0.0/22", comment = "Homelab pod network" }
  ]
}

variable "cloudflare_service_routes" {
  type = list(object({
    network = string
    comment = string
  }))
  default = [
    { network = "10.96.0.0/12", comment = "Homelab service network" }
  ]
}

variable "cloudflare_warp_routes" {
  type = list(object({
    address     = string
    description = string
  }))
  default = [
    { address = "192.168.100.0/24", description = "Homelab nodes" },
    { address = "10.244.0.0/22", description = "Homelab pods" },
    { address = "10.96.0.0/12", description = "Homelab services" }
  ]
}

variable "cloudflare_fallback_domains" {
  type = list(object({
    suffix      = string
    dns_server  = list(string)
    description = string
  }))
  default = [
    { suffix = "lab", dns_server = ["10.96.0.10"], description = "Homelab internal .lab domains" },
    { suffix = "svc.cluster.local", dns_server = ["10.96.0.10"], description = "Kubernetes service DNS" },
    { suffix = "cluster.local", dns_server = ["10.96.0.10"], description = "Kubernetes cluster DNS" }
  ]
}

variable "cloudflare_ingress_services" {
  type = map(string)
  default = {
    grafana = "http://kube-prometheus-stack-grafana.monitoring.svc.cluster.local:80"
    argocd  = "https://argocd-server.argocd.svc.cluster.local:443"
    reclaim = "http://reclaim-aws-nukeui.reclaim-nuke.svc.cluster.local:80"
    games   = "http://traefik.traefik.svc.cluster.local:80"
  }
}

variable "cloudflare_kubernetes_ingress" {
  type    = string
  default = "tcp://192.168.100.10:7555"
}

variable "github_team_names" {
  type = map(string)
  default = {
    platform_admins = "platform-admins"
    developers      = "developers"
    auditors        = "auditors"
  }
}

variable "github_team_policy_names" {
  type = map(string)
  default = {
    platform_admins = "Allow GitHub platform admins"
    developers      = "Allow GitHub developers"
    auditors        = "Allow GitHub auditors"
  }
}

variable "cloudflare_access_application_names" {
  type = map(string)
  default = {
    web             = "Homelab"
    kubernetes      = "Homelab Kubernetes API"
    warp_enrollment = "WARP device enrollment"
    app_launcher    = "App Launcher"
    github          = "GitHub Access"
  }
}

variable "cloudflare_access_application_session_duration" {
  type = map(string)
  default = {
    web        = "24h"
    kubernetes = "24h"
    github     = "24h"
  }
}

variable "cloudflare_github_identity_provider_name" {
  type    = string
  default = "GitHub"
}

variable "cloudflare_warp_service_token_name" {
  type    = string
  default = "WARP enrollment service token"
}

variable "cloudflare_zone_type" {
  type    = string
  default = "full"
}

variable "cloudflare_dns_ttl" {
  type    = number
  default = 1
}

variable "cloudflare_tunnel_secret_bytes" {
  type    = number
  default = 32
}

variable "cloudflare_certificate_requested_validity" {
  type    = number
  default = 5475
}

variable "cloudflare_certificate_rsa_bits" {
  type    = number
  default = 2048
}

variable "cloudflare_certificate_organization" {
  type    = string
  default = "Homelab"
}

variable "cloudflare_kubernetes_namespace" {
  type    = string
  default = "cloudflare"
}

variable "cloudflare_secret_name" {
  type    = string
  default = "cloudflare-origin-ca"
}

variable "cloudflare_tunnel_secret_name" {
  type    = string
  default = "cloudflared-tunnel"
}

variable "cloudflare_github_app_destination" {
  type    = string
  default = "github.essaempire.co.za"
}

variable "cloudflare_github_app_domain" {
  type    = string
  default = "github.essaempire.co.za"
}

variable "github_teams" {
  type = map(object({ name = string, description = string, privacy = string }))
  default = {
    platform_admins = { name = "platform-admins", description = "Full administrative access to the homelab", privacy = "closed" }
    developers      = { name = "developers", description = "Operational access to approved homelab applications", privacy = "closed" }
    auditors        = { name = "auditors", description = "Read-only observability access", privacy = "closed" }
  }
}

variable "github_team_memberships" {
  type    = map(object({ team_key = string, usernames = list(string), role = string }))
  default = {}
}
