# IP plan

Lab network `10.20.0.0/16`, gateway `10.20.0.1`. Our group block is **10.20.27.120 to 10.20.27.129** (10 addresses, administrative only).

All VMs use the lab mask **/16**, not /28 or /24: the block of ten is an allocation, not a subnet (assignment 5.2). Using a smaller mask would make the gateway `10.20.0.1` unreachable as it would fall outside the configured subnet.

| Address | Use | Status |
|---|---|---|
| 10.20.27.4 | outer Proxmox machine | verify, do not change |
| 10.20.27.121 | `edge01`: Traefik, DNS, Tailscale | assigned |
| 10.20.27.122 | `media01`: Jellyfin, Authentik, adminapp, join page | assigned |
| 10.20.27.123 | `game01`: Minecraft, world map | assigned |
| 10.20.27.124 to .129 | reserve (test client, rebuilds) | free |

DNS resolver for the VMs: `10.20.0.1` (lab DNS), set in `/etc/resolv.conf`. Tailscale DNS is turned off on the VMs (`--accept-dns=false`).

## Conflict check (before assigning)

Run on the Proxmox host, result recorded in the [process dossier](../process-dossier.md):

```bash
for i in $(seq 120 129); do
  arping -c 2 -w 3 -I vmbr0 10.20.27.$i >/dev/null 2>&1 && echo "10.20.27.$i IN USE" || echo "10.20.27.$i free"
done
```


## Tailscale addresses

| Node | Tailscale IP | Tag |
|---|---|---|
| edge01 | 100.95.92.24 | `tag:edge` |
| media01 | 100.117.86.0 | `tag:media` |
| game01 | 100.74.79.75 | `tag:game` |
