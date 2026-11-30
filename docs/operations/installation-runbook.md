# Installation runbook

This runbook covers the VM layout and Docker installation. Add the service deployment steps as they are tested.

## 1. Prepare Proxmox

See the [IP plan](../network/ip-plan.md), the [bridge setup](../../proxmox/network-plan.md), and the [resource budget](../architecture/resource-budget.md).

## 2. Create the VMs

Use the VM IDs, resources, network settings and Debian release in the [VM inventory](../../proxmox/vm-inventory.md). Record the VM creation commands and address checks when they are available. Set up SSH and apply the [host firewall rules](host-firewall.md).

## 3. Install Docker and Compose

On each fresh Debian VM, use Docker's convenience installer. It configures Docker's apt repository and installs Docker Engine and the Compose plugin. [Docker quick install](https://docs.docker.com/get-docker/engine/)

```bash
curl -fsSL https://get.docker.com | sudo sh
```

Record the versions, smoke test and post-install listeners on each VM. Chapter 11 specifies Compose v2. Current packages may report Compose v5, which uses the same CLI. [Docker Compose FAQ](https://docs.docker.com/compose/support-and-feedback/faq/)

```bash
sudo docker version
docker compose version
sudo docker run --rm hello-world
sudo ss -tulpn
```

Compare the listeners with the [pre-Docker inventory](listeners/before-docker.md). On `media01` and `game01`, verify the [container firewall rules](host-firewall.md#verify-after-installing-docker) before publishing backend ports.
