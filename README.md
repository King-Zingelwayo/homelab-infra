# Homelab compute infrastructure

This directory builds the local compute layer for the Kubernetes homelab. It prepares an Ubuntu workstation for KVM/libvirt, stores VM disks on a dedicated host location, and creates three Ubuntu 24.04 virtual machines with Terraform.

It intentionally stops before Kubernetes cluster bootstrap. Once this runbook is complete and the guest checks pass, continue with the Kubernetes phase using `make cluster`.

## What this creates

| Component | Configuration | Owner |
| --- | --- | --- |
| Libvirt network | NAT network `192.168.100.0/24`, gateway `192.168.100.1` | Terraform |
| Control plane | `cp-1`, 2 vCPU, 4 GiB RAM, `192.168.100.10` | Terraform |
| Worker 1 | `worker-1`, 2 vCPU, 6 GiB RAM, `192.168.100.11` | Terraform |
| Worker 2 | `worker-2`, 2 vCPU, 6 GiB RAM, `192.168.100.12` | Terraform |
| Guest disk | 50 GiB qcow2 per node by default | Terraform/libvirt |
| VM operating system | Ubuntu 24.04 LTS | cloud-init |
| Node prerequisites | containerd, kernel networking, swap disabled, kubeadm tools | cloud-init and Ansible |

The reserved MetalLB range is `192.168.100.200` through `192.168.100.220`. No DHCP addresses are assigned to the Kubernetes VMs; their cloud-init network configuration is static.

## Boundaries and responsibilities

Use the tool that owns a resource:

- Terraform owns the libvirt network, storage pool, base image, VM disks, cloud-init volumes, and domains.
- Cloud-init gives a newly created VM its initial operating-system configuration.
- Ansible makes the host and Kubernetes node prerequisites repeatable. It is also the repair path for existing VMs when cloud-init has already run.
- The GitOps repository owns in-cluster workloads after Kubernetes exists. It is not needed to bring up this compute layer.

Do not edit libvirt domains or disks manually behind Terraform's back. Make the desired change in `terraform/`, review `make plan`, and apply it through Terraform.

## Prerequisites

Before starting, confirm the workstation has:

- Ubuntu with hardware virtualization enabled in firmware and available to KVM.
- Internet access for Ubuntu, HashiCorp, Kubernetes, and Ubuntu cloud-image downloads.
- At least 8 vCPU threads available for the three VMs, more than 16 GiB of free memory for the VMs and host, and sufficient SSD capacity for VM disks.
- A dedicated directory for this homelab's VM disks. The storage target must not contain unrelated files because setup assigns its ownership to the libvirt QEMU user.
- An SSH key pair. Terraform needs the contents of the public key, normally `~/.ssh/id_ed25519.pub`.
- Your normal user able to run `sudo`.

This repository's default physical disk directory is `$HOME/libvirt-homelab`. On the current workstation, `$HOME` is on the intended large home partition. If that is not true on another host, choose a directory on the desired mounted SSD and pass it explicitly as shown below.

## One-time configuration

Start in this directory:

```bash
cd /home/thedevstudiosa/code/k8s-homelab/homelab-infra
```

Create your ignored local Terraform settings file:

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
chmod 600 terraform/terraform.tfvars
```

Edit `terraform/terraform.tfvars` and set:

```hcl
pool_path          = "/var/lib/libvirt/images/homelab"
ssh_public_key     = "ssh-ed25519 ...your public key..."
k8s_minor          = "1.37"
node_disk_size_gib = 50
```

`pool_path` is deliberately the libvirt-facing bind-mount path. Keep it aligned with the storage command below. The local `terraform.tfvars` file is ignored by Git; do not commit it, Terraform state, a kubeconfig, or credentials.

## Phase A: configure the compute host

Run the complete one-time host bootstrap:

```bash
make bootstrap-libvirt-host
```

This command:

1. Installs and enables KVM/libvirt, Terraform, and supporting tools.
2. Adds the invoking user to the `libvirt` group.
3. Enables Kernel Samepage Merging (KSM) now and at boot.
4. Installs the narrow AppArmor rule that lets QEMU read and write this homelab's disks.
5. Creates a persistent bind mount from the physical disk directory to `/var/lib/libvirt/images/homelab`.
6. Verifies the service, Terraform, group membership, KSM, mount, and local settings.
7. Re-runs the Ansible host playbook; its recap should report `changed=0`, proving it is idempotent.

The command will ask for sudo authentication once. It intentionally uses `sudo ansible-playbook` after authenticating, which avoids the prompt compatibility problem seen with Ubuntu's newer `sudo-rs` implementation.

### Choosing the VM-disk location

The default is safe only when `$HOME/libvirt-homelab` is a dedicated directory on the storage you intend to use. To place disks on another mounted SSD, use the same override for every storage-related bootstrap run:

```bash
make bootstrap-libvirt-host LIBVIRT_POOL_SOURCE=/mnt/ssd/libvirt-homelab
```

The command creates exactly this persistent `/etc/fstab` bind-mount relationship:

```text
/physical/disk/location  /var/lib/libvirt/images/homelab  none  bind  0 0
```

It prints the active mount, directory permissions, and any top-level disk files when complete. Never point `LIBVIRT_POOL_SOURCE` at `$HOME`, `/home`, a whole mounted disk, or a directory with files you do not want libvirt to own.

If your current terminal was opened before the user was added to `libvirt`, open a new terminal (or sign out and back in) before using `virsh` without sudo.

## Phase B: create the virtual machines

Validate the checked-in configuration first:

```bash
make validate
```

Initialize Terraform's local provider cache:

```bash
make init
```

Generate and read the proposed infrastructure changes:

```bash
make plan
```

Check that the plan contains only the `homelab` network/pool and the expected `cp-1`, `worker-1`, and `worker-2` resources. When it looks correct, create or reconcile them:

```bash
make apply
```

Terraform may take several minutes while it downloads the Ubuntu base image and starts the VMs. A successful `make apply` automatically finishes with their libvirt runtime state, for example:

```text
Homelab VM runtime state:
  cp-1: running
  worker-1: running
  worker-2: running
```

You can repeat that read-only check at any time:

```bash
make verify-homelab-vms
```

The VMs use local-only VNC for break-glass diagnostics. Normal administration is through SSH and Ansible; do not expose VNC to the network.

## Phase C: wait for and verify guest readiness

Cloud-init continues after libvirt says a VM is running. Wait until all three guests answer Ansible:

```bash
make ping
```

Then reconcile Kubernetes prerequisites. This is safe to run repeatedly and is the correct repair step for guest configuration:

```bash
make prepare-kubernetes-nodes
make verify-kubernetes-nodes
```

The verification output must show, for `cp-1`, `worker-1`, and `worker-2`:

- `cloud-init=ready`
- `containerd=active`
- `systemd_cgroup=true`
- `swap_devices=0`
- the expected `kubeadm` version
- the node's expected `192.168.100.x/24` address and default route through `.1`
- `internet=reachable`

At this point the whole compute infrastructure is ready. The next phase creates the Kubernetes control plane and joins workers:

```bash
make cluster
```

A successful `make cluster` also retrieves `/home/ubuntu/.kube/config` from `cp-1` to `~/.kube/homelab.conf` and sets its permissions to `0600`. To use the cluster in the current shell:

```bash
export KUBECONFIG=$HOME/.kube/homelab.conf
kubectl get nodes
kubectl -n argocd get pods
```

Persist the kubeconfig setting for future shells:

```bash
echo 'export KUBECONFIG=$HOME/.kube/homelab.conf' >> ~/.bashrc
source ~/.bashrc
```

The standalone `make retrieve-kubeconfig` target refreshes the workstation kubeconfig when needed.

Run `make cluster` only when you are ready to create the cluster; it is intentionally outside the compute-only workflow documented here.

## Phase D: verify the cluster and Argo CD

The cluster should contain three ready nodes:

```bash
kubectl get nodes
kubectl -n argocd get pods
kubectl -n argocd get applications
```

The GitOps root application is named `homelab-root`. It points to `apps/` in the `main` branch of the homelab GitOps repository and uses automated prune and self-heal:

```bash
kubectl -n argocd get application homelab-root -o wide
kubectl -n argocd wait --for=jsonpath='{.status.health.status}'=Healthy application/homelab-root --timeout=5m
```

To access the Argo CD UI locally:

```bash
kubectl -n argocd port-forward svc/argocd-server 8080:443
```

Open `https://localhost:8080` and accept the local certificate warning if prompted.

Argo CD's initial administrator password can be retrieved from the cluster when needed:

```bash
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 --decode && echo
```

The default login username is `admin`. Argo CD does not use one fixed password across installations: the installation manifest creates a random initial password stored in `argocd-initial-admin-secret`.

For a persistent homelab installation, change the initial password or configure another supported authentication method before exposing Argo CD beyond localhost. Keep the password in a secret manager and do not commit it to Git.

## Day-two operations

| Need | Command | Result |
| --- | --- | --- |
| Check the host | `make verify-libvirt-host` | Shows libvirtd, Terraform, group, KSM, storage mount, and tfvars status. |
| Check VM power state | `make verify-homelab-vms` | Shows only the three homelab domains. |
| Check SSH/Ansible reachability | `make ping` | Pings the Kubernetes inventory group. |
| Repair/reconcile VM prerequisites | `make prepare-kubernetes-nodes` | Reapplies containerd, networking, swap, and kubeadm prerequisites. |
| Check node prerequisites | `make verify-kubernetes-nodes` | Prints the readiness evidence without changing nodes. |
| Refresh workstation kubeconfig | `make retrieve-kubeconfig` | Copies `cp-1`'s admin kubeconfig to `~/.kube/homelab.conf`. |
| Review an infrastructure change | `make plan` | Shows Terraform's proposed changes. |

For a change such as disk size, CPU, RAM, image, or networking, edit the Terraform input or code, run `make plan`, understand whether Terraform will replace a resource, and only then run `make apply`. VM storage volumes cannot be updated in place by libvirt; changes that require replacement must be treated as data-affecting operations.

## Troubleshooting

### Host setup cannot install `qemu-kvm`

On newer Ubuntu releases, `qemu-kvm` can be a virtual package without an installation candidate. The host playbook deliberately installs `qemu-system-x86`, the concrete provider package, instead. Run the current `make bootstrap-libvirt-host`; do not add a manual `qemu-kvm` package override.

### Terraform creates VMs but they cannot boot or QEMU cannot open disks

Confirm the persistent bind mount and permissions:

```bash
make verify-libvirt-host
findmnt /var/lib/libvirt/images/homelab
```

The physical source directory must be dedicated to this homelab and must be accessible to the `libvirt-qemu` process. Re-run `make configure-libvirt-storage` using the same `LIBVIRT_POOL_SOURCE` value if needed. The host playbook supplies the AppArmor permission for `/var/lib/libvirt/images/homelab`; avoid changing `pool_path` to an arbitrary location.

### A VM is running but `make ping` fails

Give cloud-init time to complete, then inspect the targeted guest from the host:

```bash
virsh -c qemu:///system domifaddr cp-1
sudo tail -n 120 /var/log/libvirt/qemu/cp-1.log
```

Check that the VM address matches the table above, and that the host's SSH public key in `terraform.tfvars` is the correct public key. If it has already booted, updating cloud-init inputs alone will not replay them; use `make prepare-kubernetes-nodes` for the supported guest prerequisite reconciliation.

### Node verification reports a failed prerequisite

Run the reconciliation, then verification again:

```bash
make prepare-kubernetes-nodes
make verify-kubernetes-nodes
```

This handles the expected prerequisites, including a generated containerd configuration with `SystemdCgroup = true`, required kernel modules and sysctls, disabled swap, and held Kubernetes packages.

### Argo CD namespace is reported as missing

If `kubectl -n argocd get secret argocd-initial-admin-secret` returns `namespaces "argocd" not found`, the command is probably using no kubeconfig or pointing at a different cluster.

Activate the homelab kubeconfig:

```bash
export KUBECONFIG=$HOME/.kube/homelab.conf
kubectl config current-context
kubectl get namespace argocd
kubectl -n argocd get secret argocd-initial-admin-secret
```

The homelab context is `kubernetes-admin@kubernetes` and the API server is `https://192.168.100.10:6443`. If `~/.kube/homelab.conf` is missing, refresh it:

```bash
make retrieve-kubeconfig
```

As a direct control-plane check, the secret can also be read through the control plane's administrative kubeconfig:

```bash
cd homelab-infra/ansible
ansible -i inventory/hosts.yml cp-1 -m shell \
  -a 'kubectl --kubeconfig=/etc/kubernetes/admin.conf -n argocd get secret argocd-initial-admin-secret'
```

Persist the workstation kubeconfig setting for future shells:

```bash
echo 'export KUBECONFIG=$HOME/.kube/homelab.conf' >> ~/.bashrc
source ~/.bashrc
```

## Safety and repository hygiene

This workflow never runs `terraform destroy`, `kubeadm reset`, or a recursive deletion. Do not run those commands casually: they can remove VM disks or cluster state. For any destructive rebuild, first identify the exact affected VM disks and state, make a backup plan, and obtain explicit approval.

Keep local or generated material out of Git:

- `terraform/terraform.tfvars`
- Terraform state and `.terraform/`
- kubeconfigs
- SSH private keys
- Grafana or other application secrets

`NOTES.md` records completed phases and reproducible commands without credentials. Update it when a phase is completed or the operating procedure materially changes.
