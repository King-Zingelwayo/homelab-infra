variable "pool_path" {
  type = string
}

variable "ubuntu_image" {
  type = string
}

variable "ssh_public_key" {
  type = string
}

variable "k8s_minor" {
  type = string
}

variable "node_disk_size_gib" {
  type = number
}

variable "pool_name" {
  type = string
}

variable "network_name" {
  type = string
}

variable "network_address" {
  type = string
}

variable "network_prefix" {
  type = number
}

variable "ubuntu_volume_name" {
  type = string
}

variable "node_volume_format" {
  type    = string
  default = "qcow2"
}

variable "domain_type" {
  type    = string
  default = "kvm"
}

variable "domain_machine" {
  type    = string
  default = "q35"
}

variable "domain_vnc_listen" {
  type    = string
  default = "127.0.0.1"
}

variable "nodes" {
  description = "Virtual machines and their network and sizing configuration."
  type = map(object({
    ip         = string
    vcpu       = number
    memory_mib = number
  }))
}

variable "node_volume_suffix" {
  type    = string
  default = ".qcow2"
}

variable "cloudinit_volume_suffix" {
  type    = string
  default = "-seed.iso"
}

variable "memory_unit" {
  type    = string
  default = "MiB"
}

variable "disk_device" {
  type    = string
  default = "disk"
}

variable "disk_bus" {
  type    = string
  default = "virtio"
}

variable "disk_target_device" {
  type    = string
  default = "vda"
}

variable "cdrom_bus" {
  type    = string
  default = "sata"
}

variable "cdrom_target_device" {
  type    = string
  default = "sda"
}

variable "network_interface_model" {
  type    = string
  default = "virtio"
}
