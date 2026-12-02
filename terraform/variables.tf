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
  description = "Virtual capacity of each thin-provisioned qcow2 node disk, in GiB."
  type        = number
  default     = 50

  validation {
    condition     = var.node_disk_size_gib >= 20
    error_message = "Each node disk must be at least 20 GiB."
  }
}
