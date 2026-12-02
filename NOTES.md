# Homelab notes

## Phase 0 — scaffolded (2026-12-02)

- Created Terraform, Ansible, and GitOps source files from the approved empty folders.
- Fixed topology: libvirt NAT `192.168.100.0/24`; nodes `.10`, `.11`, `.12`; MetalLB `.200-.220`; VM sizes are unchanged from the brief.
- Kubernetes minor is intentionally not selected until Phase 2, where it must be checked against the current CKA exam.
- Migrated Terraform to the current `dmacvicar/libvirt` provider `0.9.9`. The 0.9 provider has a breaking XML-aligned schema: pools, networks, volumes, domain devices, and cloud-init were converted and validated before any state existed.
- Phase 1 host is Ubuntu 26.04 LTS (not the originally assumed 24.04). Replaced the unavailable virtual `qemu-kvm` package with concrete `qemu-system-x86`, which is installable on both supported releases.
- Corrected KSM persistence: `/etc/sysfs.d` is not an Ubuntu configuration directory and KSM is not a sysctl. A systemd tmpfiles rule now writes `1` to `/sys/kernel/mm/ksm/run` at boot and is applied immediately.
- Updated the HashiCorp repository task to use `ansible_facts['distribution_release']`, avoiding Ansible core's deprecated top-level fact-variable injection.
- Added `make bootstrap-libvirt-host`, which configures and verifies the local KVM/libvirt workstation, provisions its persistent SSD-backed libvirt bind mount, then runs configuration a second time to show idempotency.
- Strengthened `make configure-libvirt-storage` by explicitly enforcing `libvirt-qemu:libvirt` ownership and `0770` mode on the physical VM-disk directory; this is required for QEMU to create VM disks through the bind mount.

## Phase 2 — VM plan (in progress)

- Selected Kubernetes `1.37` after checking the current CKA certification page on 2026-12-02. The Linux Foundation lists the CKA exam as based on Kubernetes v1.37.
- Terraform apply exposed a libvirt `0.9.9` validation requirement: qcow2 overlays must declare a virtual capacity. Added `node_disk_size_gib = 50`; qcow2 remains thin-provisioned, so storage is consumed only as guests write data.
- The first VM apply created all resources but left the three domains shut off. In provider `0.9.x`, `autostart` only controls host-boot behavior; added `running = true` so Terraform also starts domains immediately.
- QEMU start failed because the provider-created base/overlay QCOW2 files were `root:root 0600`, while Ubuntu runs QEMU as `libvirt-qemu:kvm`. The provider cannot update an existing volume's target permissions without replacement, so QEMU ownership is reconciled idempotently by the dedicated storage target instead. It has corrected all existing homelab files to `libvirt-qemu:kvm`.
- AppArmor still denied QEMU writes despite correct Unix ownership. Added a local override (included by Ubuntu's libvirt QEMU abstraction) allowing only `/var/lib/libvirt/images/homelab/**`; the host playbook reloads AppArmor when the policy changes.
- Guest network validation revealed a domain disk-format error: libvirt defaulted the qcow2 OS disks to `raw`, preventing normal guest boot. Declared the QEMU disk driver as `qcow2` explicitly.
- Enabled ACPI explicitly (the provider otherwise emitted `acpi=off`) and added a VNC display bound only to `127.0.0.1` to support host-local boot diagnostics while finishing VM validation.
- Fixed Make-launched Ansible configuration discovery by exporting `ANSIBLE_CONFIG`. Without it, commands run from the repository root did not load `ansible/ansible.cfg`, including the disposable-lab host-key policy.
- Cloud-init package installation raced with `runcmd` on workers, causing a false success marker without containerd. The template now explicitly installs containerd under `set -eu`; `make prepare-kubernetes-nodes` reconciles existing VMs idempotently, and cluster bootstrap includes the same prerequisite role.
- The first failed cloud-init attempt left empty containerd configuration files on workers. The prerequisite role now regenerates a missing **or zero-length** config before enforcing `SystemdCgroup = true`.
- Added `make verify-kubernetes-nodes` for a concise pre-kubeadm readiness report across all VMs.
- Replaced the verification target's deprecated Ansible one-line callback with a read-only verification playbook; its probe tasks now correctly report `ok` rather than `changed`.

## Phase 3 — GitOps repository preparation (2026-12-02)

- Public repository configured for GitHub user `King-Zingelwayo`: `https://github.com/King-Zingelwayo/homelab-gitopts.git`.
- Replaced all Argo CD repository URL placeholders, initialized the local `main` branch, and committed `ec81ec3` (`Initial homelab GitOps configuration`). No push or credentials were used.
- Created `~/homelab-gitops` as a symlink to the workspace repository at `/home/thedevstudiosa/code/k8s-homelab/homelab-gitops`.
- Added `make verify-homelab-vms`; it reports the runtime state of the three homelab VMs, and runs automatically after a successful `make apply`.
- No host configuration, Terraform apply, VM creation, cluster bootstrap, or credential operation has been performed.

## Phase 4 — Kubernetes cluster and workstation access (2026-12-02)

- Completed Kubernetes cluster bootstrap with `make cluster`.
- All nodes report `Ready`: `cp-1`, `worker-1`, and `worker-2`.
- Argo CD v3.3.3 is installed in the `argocd` namespace and the root application has been applied.
- Increased the `argocd-server` rollout timeout from 5 to 10 minutes because cold image pulls took several minutes on the homelab nodes.
- Added `make retrieve-kubeconfig`, which fetches `/home/ubuntu/.kube/config` from `cp-1` to `~/.kube/homelab.conf` and enforces mode `0600`.
- `make cluster` now retrieves the kubeconfig automatically after successful bootstrap.
- Verified the workstation kubeconfig with `kubectl get nodes`; the API endpoint is `https://192.168.100.10:6443`.
- Verified live cluster state: `cp-1`, `worker-1`, and `worker-2` are all `Ready` with Kubernetes `v1.37.3`.
- Verified the Argo CD `homelab-root` application: health is `Healthy` and sync status is `Unknown` until reconciliation reports repository sync state.
- Argo CD's default login username is `admin`; its installation generates a random password stored in `argocd-initial-admin-secret` rather than a fixed shared password.
- Resolved `namespaces "argocd" not found`: the Argo CD namespace was present and healthy, but the workstation command was not using `~/.kube/homelab.conf`.
- Verified directly on `cp-1` with `/etc/kubernetes/admin.conf` that `argocd` is active and `argocd-initial-admin-secret` exists.

## Phase 5 — hardening and pinning (2026-12-02)

- Replaced wildcard Helm `targetRevision: "*"` values in the GitOps applications with exact chart versions.
- Pinned chart versions:

| Application | Chart | Pinned version | Live check |
|---|---|---|---|
| cert-manager | `cert-manager` | `v1.21.3` | Live chart label `cert-manager-v1.21.3`; app v1.21.3 |
| MetalLB | `metallb` | `0.16.2` | Live Helm chart label `metallb-0.16.2`; controller/speaker v0.16.2 |
| metrics-server | `metrics-server` | `3.14.0` | Live Helm chart label `metrics-server-3.14.0`; app v0.9.0 |
| kube-prometheus-stack | `kube-prometheus-stack` | `94.4.0` | Latest chart metadata with live operator v0.95.2 components |
| Traefik | `traefik` | `43.0.0` | Exact latest chart version from the chart index; application status remains to be reconciled |
| local-path-provisioner | `local-path-provisioner` | `0.0.38` | Corrected repository to `https://charts.containeroo.ch`; chart appVersion v0.0.36 |

- Cilium is installed outside Argo CD and remains healthy: Helm chart/image `1.20.5` at `quay.io/cilium/cilium:v1.20.5`.
- Grafana credentials are still not production-hardened: the manifest contains the temporary password `CHANGE_ME_BEFORE_PRODUCTION` and the secret is not managed safely by GitOps.
- Current remaining TODOs:
  - Move Cilium under Argo CD management.
  - Implement and test etcd backup/restore.
  - Replace the Grafana placeholder password and manage it as a secret outside Git.
- Fixed metrics-server TLS certificate validation by enabling `serverTLSBootstrap: true` and setting `--node-ip` for every kubelet. Approved the kubelet-serving CSRs for cp-1, worker-1, and worker-2; all serving certificates now include both hostname DNS SAN and node IP SAN. metrics-server restarted successfully, reports Synced/Healthy, and `kubectl top nodes` now works.
- Remaining application caveats: podinfo deployment is 2/2 ready but Argo CD may display Progressing, while `local-path-provisioner` and `traefik` currently report Unknown sync status. They require reconciliation and end-to-end ingress verification before Phase 5 can close.

## Reproduction

```bash
make -C homelab-infra validate
terraform -chdir=homelab-infra/terraform init
terraform -chdir=homelab-infra/terraform validate
```
