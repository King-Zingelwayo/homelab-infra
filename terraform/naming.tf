locals {
  nodes = {
    cp-1     = { ip = "192.168.100.10", vcpu = 2, memory_mib = 4096 }
    worker-1 = { ip = "192.168.100.11", vcpu = 3, memory_mib = 6144 }
    worker-2 = { ip = "192.168.100.12", vcpu = 3, memory_mib = 6144 }
  }
}
