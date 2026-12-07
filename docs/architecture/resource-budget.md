# Resource budget

Hard limit of the Proxmox machine: **5 cores, 15 GB RAM, 75 GB storage**.

| VM | vCPU | RAM | Disk | Biggest consumer |
|---|---:|---:|---:|---|
| edge01 | 1 | 1.5 GB | 10 GB | Traefik, CoreDNS (small) |
| media01 | 2 | 5.5 GB | 28 GB | Authentik server+worker (~1.5 to 2 GB), PostgreSQL, Jellyfin (limit 1.5 GB) |
| game01 | 2 | 3.5 GB | 12 GB | Minecraft (heap 2 GB, container limit 2.5 GB) |
| **VMs total** | **5** | **10.5 GB** | **50 GB** | |
| Left for Proxmox host | | **4.5 GB** | **25 GB** | host, ISO, logs, one temporary snapshot per VM |

Rules we follow:

- RAM is fixed per VM (ballooning off), so the sum never exceeds physical RAM and the host does not swap.
- At least 15 GB storage stays free on the host. Check with `pvesm status` and `df -h` after each milestone.
- The [Docker daemon config](../../scripts/files/daemon.json) sets a target of three 10 MB log files per container. Verify it is in place at `/etc/docker/daemon.json` on each VM before deploying services.
- During Jellyfin and Minecraft tests we record CPU, RAM and disk (`PVE-01`).

## Measurements

| Date | Moment | Host CPU | Host RAM used | Host storage free | Notes |
|---|---|---|---|---|---|
| 2026-12-07 | all services running (Minecraft, Jellyfin, Authentik, Traefik) | 5 cores | 11 GiB of 13 GiB used, 1.9 GiB available, no swap | `local-zfs` 53.6 GB free of 69.6 GB (23 % used), `local` 53.6 GB free | host reports 13 GiB RAM, not 15 GB; ZFS ARC cache counts as used |
