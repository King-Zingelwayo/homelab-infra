ANSIBLE_DIR := ansible
TF_DIR := terraform
KUBECONFIG := $(HOME)/.kube/homelab.conf
LIBVIRT_POOL_SOURCE ?= $(HOME)/libvirt-homelab
LIBVIRT_POOL_PATH ?= /var/lib/libvirt/images/homelab

# ansible.cfg lives below this Makefile, so explicitly export it. Otherwise
# Ansible launched from the repository root silently uses global defaults.
export ANSIBLE_CONFIG := $(CURDIR)/$(ANSIBLE_DIR)/ansible.cfg

.PHONY: init plan apply ping cluster prepare-kubernetes-nodes verify-kubernetes-nodes validate configure-libvirt-host configure-libvirt-storage verify-libvirt-host verify-homelab-vms bootstrap-libvirt-host retrieve-kubeconfig

# Configures the local KVM/libvirt workstation, verifies it, then runs the
# configuration a second time. The second execution must report changed=0.
bootstrap-libvirt-host:
	@printf '\n==> Configuring the local KVM/libvirt host\n'
	@$(MAKE) --no-print-directory configure-libvirt-host
	@printf '\n==> Configuring SSD-backed libvirt storage\n'
	@$(MAKE) --no-print-directory configure-libvirt-storage
	@printf '\n==> Verifying the local KVM/libvirt host\n'
	@$(MAKE) --no-print-directory verify-libvirt-host
	@printf '\n==> Re-running host configuration (expect changed=0)\n'
	@$(MAKE) --no-print-directory configure-libvirt-host
	@printf '\n==> Local KVM/libvirt host bootstrap complete\n'

# Ubuntu's sudo-rs rewrites Ansible's custom become prompt. Authenticate sudo
# before Ansible starts, then run it as root to avoid that prompt mismatch.
configure-libvirt-host:
	@printf 'Authenticating sudo for host configuration...\n'
	@sudo -v
	@sudo ansible-playbook -i $(ANSIBLE_DIR)/inventory/hosts.yml $(ANSIBLE_DIR)/host-setup.yml

# Stores VM disks on the host's large data volume but exposes them beneath
# /var/lib/libvirt, the conventional path accepted by libvirt and AppArmor.
# The fstab entry and active bind mount are created only if absent.
configure-libvirt-storage:
	@printf 'Physical VM-disk directory: $(LIBVIRT_POOL_SOURCE)\n'
	@printf 'Libvirt/AppArmor-facing path: $(LIBVIRT_POOL_PATH)\n'
	@sudo install -d -o libvirt-qemu -g libvirt -m 0770 $(LIBVIRT_POOL_SOURCE)
	@sudo chown -R libvirt-qemu:kvm $(LIBVIRT_POOL_SOURCE)
	@sudo chmod 0770 $(LIBVIRT_POOL_SOURCE)
	@sudo install -d -o root -g root -m 0755 $(LIBVIRT_POOL_PATH)
	@sudo sh -c 'grep -Fqx "$(LIBVIRT_POOL_SOURCE) $(LIBVIRT_POOL_PATH) none bind 0 0" /etc/fstab || printf "%s\\n" "$(LIBVIRT_POOL_SOURCE) $(LIBVIRT_POOL_PATH) none bind 0 0" >> /etc/fstab'
	@sudo mountpoint -q $(LIBVIRT_POOL_PATH) || sudo mount --bind $(LIBVIRT_POOL_SOURCE) $(LIBVIRT_POOL_PATH)
	@sudo systemctl daemon-reload
	@printf 'Active storage mount:\n'
	@findmnt $(LIBVIRT_POOL_PATH)
	@printf 'VM-disk directory permissions:\n'
	@stat -c '%A %U %G %n' $(LIBVIRT_POOL_SOURCE)
	@find $(LIBVIRT_POOL_SOURCE) -maxdepth 1 -type f -printf '%M %u:%g %f\n' | sort
	@printf 'Storage configuration complete.\n'
# Read-only checks for the KVM/libvirt host desired state.
verify-libvirt-host:
	@printf 'libvirtd service state:\n'
	@systemctl is-active libvirtd
	@printf 'libvirtd boot state:\n'
	@systemctl is-enabled libvirtd
	@printf 'Terraform version:\n'
	@terraform version | sed -n '1,2p'
	@printf 'Current user groups (must include libvirt):\n'
	@id -nG
	@printf 'KSM enabled value (must be 1):\n'
	@cat /sys/kernel/mm/ksm/run
	@printf 'Active libvirt storage mount:\n'
	@findmnt $(LIBVIRT_POOL_PATH)
	@test -f $(TF_DIR)/terraform.tfvars
	@printf 'Terraform local settings: present\n'

init:
	terraform -chdir=$(TF_DIR) init

plan:
	terraform -chdir=$(TF_DIR) plan

apply:
	terraform -chdir=$(TF_DIR) apply
	@$(MAKE) --no-print-directory verify-homelab-vms

# Shows the libvirt runtime state of the Kubernetes homelab VMs only.
verify-homelab-vms:
	@printf 'Homelab VM runtime state:\n'
	@for vm_name in cp-1 worker-1 worker-2; do \
		virsh -c qemu:///system domstate "$$vm_name" | sed -n "1s/^/  $$vm_name: /p"; \
	done

ping:
	ansible -i $(ANSIBLE_DIR)/inventory/hosts.yml k8s -m ping

cluster:
	ansible-playbook -i $(ANSIBLE_DIR)/inventory/hosts.yml $(ANSIBLE_DIR)/cluster-bootstrap.yml
	@$(MAKE) --no-print-directory retrieve-kubeconfig

# Reconciles containerd, kernel networking, swap, and kubeadm tools on VMs.
prepare-kubernetes-nodes:
	ansible-playbook -i $(ANSIBLE_DIR)/inventory/hosts.yml $(ANSIBLE_DIR)/node-prereqs.yml

# Reports the Kubernetes node prerequisites required before kubeadm bootstrap.
verify-kubernetes-nodes:
	@ansible-playbook -i $(ANSIBLE_DIR)/inventory/hosts.yml $(ANSIBLE_DIR)/verify-kubernetes-nodes.yml

validate:
	terraform -chdir=$(TF_DIR) fmt -check
	ansible-playbook -i $(ANSIBLE_DIR)/inventory/hosts.yml --syntax-check $(ANSIBLE_DIR)/host-setup.yml
	ansible-playbook -i $(ANSIBLE_DIR)/inventory/hosts.yml --syntax-check $(ANSIBLE_DIR)/node-prereqs.yml
	ansible-playbook -i $(ANSIBLE_DIR)/inventory/hosts.yml --syntax-check $(ANSIBLE_DIR)/verify-kubernetes-nodes.yml
	ansible-playbook -i $(ANSIBLE_DIR)/inventory/hosts.yml --syntax-check $(ANSIBLE_DIR)/cluster-bootstrap.yml
	ansible-playbook -i $(ANSIBLE_DIR)/inventory/hosts.yml --syntax-check $(ANSIBLE_DIR)/cluster-reset.yml

retrieve-kubeconfig:
	@mkdir -p $(HOME)/.kube
	ansible -i $(ANSIBLE_DIR)/inventory/hosts.yml cp-1 -m ansible.builtin.fetch \
		-a 'src=/home/ubuntu/.kube/config dest=$(KUBECONFIG) flat=true'
	@chmod 600 $(KUBECONFIG)
	@printf 'Kubeconfig: %s\n' $(KUBECONFIG)
	@printf 'Activate it for this shell:\n  export KUBECONFIG=%s\n' $(KUBECONFIG)
