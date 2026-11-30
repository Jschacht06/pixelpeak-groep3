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

## 4. Set up CoreDNS and Tailscale split DNS

On `edge01`, check that the lab and Tailscale addresses from the [IP plan](../network/ip-plan.md) are present and that TCP and UDP port 53 are available on those addresses. The [Corefile](../../edge01/dns/Corefile) binds each address and serves `pixelpeak.test` with records for that network. CoreDNS uses host networking so it can bind those interfaces directly and use the existing UFW DNS rules. [CoreDNS bind](https://coredns.io/plugins/bind/)

```bash
cd /opt/pixelpeak-groep3/edge01
sudo docker compose up -d coredns
sudo docker compose ps
sudo ss -tulpn 'sport = :53'
```

From a Tailscale-connected Windows client, query CoreDNS directly before changing the tailnet DNS settings. Repeat from a lab client against `10.20.27.121` where available.

```powershell
Resolve-DnsName -Name jellyfin.pixelpeak.test -Type A -Server 100.95.92.24 -DnsOnly
Resolve-DnsName -Name mc.pixelpeak.test -Type A -Server 100.95.92.24 -DnsOnly
```

In the Tailscale admin console under **DNS**, add `100.95.92.24` as a custom nameserver and enable **Restrict to domain** for `pixelpeak.test`. Confirm the Windows client uses Tailscale DNS settings. Test without `-Server` so Windows uses the split DNS policy. [Tailscale DNS](https://tailscale.com/docs/reference/dns-in-tailscale)

```powershell
'jellyfin', 'map', 'mc' | ForEach-Object { Resolve-DnsName -Name "${_}.pixelpeak.test" -Type A -DnsOnly -NoHostsFile }
```

Jellyfin, Authentik, admin, join and map resolve to `edge01`. Minecraft resolves to `game01`. On Tailscale those answers should be `100.95.92.24` and `100.74.79.75`, respectively. Queries to the lab DNS listener return `10.20.27.121` and `10.20.27.123`. Save the split DNS results for [DNS-01](../testing/acceptance-tests.md#dns-01).
