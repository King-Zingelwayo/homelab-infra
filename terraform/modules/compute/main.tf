resource "libvirt_pool" "homelab" {
  name = var.pool_name
  type = "dir"
  target = {
    path = var.pool_path
  }
}

resource "libvirt_network" "homelab" {
  name      = var.network_name
  autostart = true
  forward = {
    mode = "nat"
  }
  ips = [{
    address = var.network_address
    prefix  = var.network_prefix
  }]
}

resource "libvirt_volume" "ubuntu" {
  name = var.ubuntu_volume_name
  pool = libvirt_pool.homelab.name
  target = {
    format = {
      type = var.node_volume_format
    }
  }
  create = {
    content = {
      url = var.ubuntu_image
    }
  }
}

resource "libvirt_volume" "node" {
  for_each = local.nodes
  name     = "${each.key}${var.node_volume_suffix}"
  pool     = libvirt_pool.homelab.name
  capacity = var.node_disk_size_gib * 1024 * 1024 * 1024
  target = {
    format = {
      type = var.node_volume_format
    }
  }
  backing_store = {
    path = libvirt_volume.ubuntu.path
    format = {
      type = var.node_volume_format
    }
  }
}

resource "libvirt_cloudinit_disk" "node" {
  for_each       = local.nodes
  name           = "${each.key}${var.cloudinit_volume_suffix}"
  meta_data      = templatefile("${path.module}/templates/meta-data.yaml.tftpl", { hostname = each.key })
  user_data      = templatefile("${path.module}/templates/user-data.yaml.tftpl", { hostname = each.key, ssh_public_key = var.ssh_public_key, k8s_minor = var.k8s_minor })
  network_config = templatefile("${path.module}/templates/network-config.yaml.tftpl", { ip = each.value.ip })
}

resource "libvirt_volume" "cloudinit" {
  for_each = local.nodes
  name     = "${each.key}${var.cloudinit_volume_suffix}"
  pool     = libvirt_pool.homelab.name
  create = {
    content = {
      url = libvirt_cloudinit_disk.node[each.key].path
    }
  }
}

resource "libvirt_domain" "node" {
  for_each    = local.nodes
  name        = each.key
  type        = var.domain_type
  memory      = each.value.memory_mib
  memory_unit = var.memory_unit
  vcpu        = each.value.vcpu
  autostart   = true
  running     = true
  os = {
    type         = "hvm"
    type_arch    = "x86_64"
    type_machine = var.domain_machine
  }
  features = {
    acpi = true
  }
  devices = {
    disks = [
      {
        device = var.disk_device
        driver = {
          name = "qemu"
          type = var.node_volume_format
        }
        source = {
          volume = {
            pool   = libvirt_pool.homelab.name
            volume = libvirt_volume.node[each.key].name
          }
        }
        target = {
          dev = var.disk_target_device
          bus = var.disk_bus
        }
      },
      {
        device    = "cdrom"
        read_only = true
        source = {
          volume = {
            pool   = libvirt_pool.homelab.name
            volume = libvirt_volume.cloudinit[each.key].name
          }
        }
        target = {
          dev = var.cdrom_target_device
          bus = var.cdrom_bus
        }
      }
    ]
    interfaces = [
      {
        type = "network"
        source = {
          network = {
            network = libvirt_network.homelab.name
          }
        }
        model = {
          type = var.network_interface_model
        }
      }
    ]
    graphics = [
      {
        vnc = {
          auto_port = true
          listen    = var.domain_vnc_listen
        }
      }
    ]
  }
}
