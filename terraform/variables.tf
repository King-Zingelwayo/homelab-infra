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

variable "cloudflare_access_emails" {
  description = "Identity email addresses allowed to use protected applications."
  type        = list(string)
  default     = ["ndlovu.dev@outlook.com"]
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
