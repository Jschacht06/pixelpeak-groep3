# VM inventory

| VMID | Name | vCPU | RAM (fixed, no balloon) | Disk | NIC | IP | OS |
|---:|---|---:|---:|---:|---|---|---|
| 201 | edge01 | 1 | 1536 MB | 10 GB | virtio on vmbr0 | 10.20.27.121/16 | Debian 13 minimal |
| 202 | media01 | 2 | 5632 MB | 28 GB | virtio on vmbr0 | 10.20.27.122/16 | Debian 13 minimal |
| 203 | game01 | 2 | 3584 MB | 12 GB | virtio on vmbr0 | 10.20.27.123/16 | Debian 13 minimal |
| | **Total** | **5** | **10 752 MB** | **50 GB** | | | |

Checked against `qm list` and `qm config` on 2026-12-07: matches. Disks on `local-zfs`, NICs have the Proxmox `firewall=1` flag set.

Create commands are in the [installation runbook](../docs/operations/installation-runbook.md#2-create-the-vms). Update this table if anything changes and log the reason as an ADR.

## Snapshots

Maximum one temporary snapshot per VM, deleted after the test (assignment 4.1).

| VM | Snapshot | Created | Reason | Deleted |
|---|---|---|---|---|
| | | | | |
