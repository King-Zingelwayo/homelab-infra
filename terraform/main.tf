resource "libvirt_pool" "homelab" {
  name = "homelab"
  type = "dir"
  target = {
    path = var.pool_path
  }
}

resource "libvirt_network" "homelab" {
  name      = "homelab"
  autostart = true
  forward = {
    mode = "nat"
  }
  ips = [{
    address = "192.168.100.1"
    prefix  = 24
  }]
}

resource "libvirt_volume" "ubuntu" {
  name = "ubuntu-24.04-base.qcow2"
  pool = libvirt_pool.homelab.name
  target = {
    format = {
      type = "qcow2"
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
  name     = "${each.key}.qcow2"
  pool     = libvirt_pool.homelab.name
  capacity = var.node_disk_size_gib * 1024 * 1024 * 1024
  target = {
    format = {
      type = "qcow2"
    }
  }
  backing_store = {
    path = libvirt_volume.ubuntu.path
    format = {
      type = "qcow2"
    }
  }
}

resource "libvirt_cloudinit_disk" "node" {
  for_each       = local.nodes
  name           = "${each.key}-seed.iso"
  meta_data      = templatefile("${path.module}/templates/meta-data.yaml.tftpl", { hostname = each.key })
  user_data      = templatefile("${path.module}/templates/user-data.yaml.tftpl", { hostname = each.key, ssh_public_key = var.ssh_public_key, k8s_minor = var.k8s_minor })
  network_config = templatefile("${path.module}/templates/network-config.yaml.tftpl", { ip = each.value.ip })
}

resource "libvirt_volume" "cloudinit" {
  for_each = local.nodes
  name     = "${each.key}-seed.iso"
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
  type        = "kvm"
  memory      = each.value.memory_mib
  memory_unit = "MiB"
  vcpu        = each.value.vcpu
  autostart   = true
  running     = true
  os = {
    type         = "hvm"
    type_arch    = "x86_64"
    type_machine = "q35"
  }
  features = {
    acpi = true
  }
  devices = {
    disks = [
      {
        device = "disk"
        driver = {
          name = "qemu"
          type = "qcow2"
        }
        source = {
          volume = {
            pool   = libvirt_pool.homelab.name
            volume = libvirt_volume.node[each.key].name
          }
        }
        target = {
          dev = "vda"
          bus = "virtio"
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
          dev = "sda"
          bus = "sata"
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
          type = "virtio"
        }
      }
    ]
    graphics = [
      {
        vnc = {
          auto_port = true
          listen    = "127.0.0.1"
        }
      }
    ]
  }
}
