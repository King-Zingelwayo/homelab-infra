# Kubernetes homelab infrastructure

This repository provisions three Ubuntu 24.04 KVM virtual machines and bootstraps a kubeadm cluster. Terraform owns the libvirt network, disks, cloud-init ISOs, and VMs. Ansible configures the host and runs the repeatable kubeadm bootstrap.

The fixed topology is `cp-1` (2 vCPU / 4 GiB at `192.168.100.10`), `worker-1` and `worker-2` (3 vCPU / 6 GiB each at `.11` and `.12`). The MetalLB address range is `.200` through `.220`.

## Safe workflow

1. Copy `terraform/terraform.tfvars.example` to `terraform/terraform.tfvars` and set a libvirt-accessible pool path.
2. Complete and verify host prerequisites with `make bootstrap-libvirt-host`. It prompts for sudo, configures the local KVM/libvirt workstation and its persistent SSD-backed libvirt storage bind mount, verifies libvirt/Terraform/KSM/storage, then reruns the playbook to prove idempotency (`changed=0`). Set `terraform/terraform.tfvars` before Terraform planning.

The storage target defaults to `$HOME/libvirt-homelab` as the physical directory and `/var/lib/libvirt/images/homelab` as the libvirt/AppArmor-facing bind mount. Override it only when intentionally using another mounted data volume:

```bash
make configure-libvirt-storage LIBVIRT_POOL_SOURCE=/mnt/ssd/libvirt-homelab
```
3. Review `make plan`, then run `make apply` only after approving the plan.
4. Wait for `make ping` to succeed, then run `make cluster`.

Before bootstrapping the cluster, run `make prepare-kubernetes-nodes` to reconcile VM prerequisites and `make verify-kubernetes-nodes` to report cloud-init, containerd, cgroups, swap, kubeadm, networking, and Internet access.

After Terraform creates or updates the VMs, use `make verify-homelab-vms` to show the runtime state of `cp-1`, `worker-1`, and `worker-2`. The `make apply` target runs this verification automatically after a successful apply.

`NOTES.md` records completed phases and reproducible commands. It deliberately contains no credentials or kubeconfig.
