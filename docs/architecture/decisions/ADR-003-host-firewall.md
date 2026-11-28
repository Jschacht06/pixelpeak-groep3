# ADR-003: ufw host firewall on every VM, plus a Docker block on media01 and game01

- Status: accepted
- Date: 2026-11-28

## Context
All VMs share one bridge (no VLANs allowed), so nothing between the VMs filters traffic. Only edge01 may reach the web backends on media01 and game01 (assignment 5.3, 6.3). Ports published by Docker skip ufw's normal rules.

## Decision
ufw with `default deny incoming` on all three VMs (deny by omission, course Ch3). On media01 and game01 an extra block in `/etc/ufw/after.rules` (`<host>/host/ufw-docker.rules`) filters container traffic in Docker's `DOCKER-USER` chain: from the lab network only 10.20.27.121 may open connections to containers; on game01 Minecraft TCP 25565 is also open. Commands: [host-firewall.md](../../operations/host-firewall.md).

## Alternatives considered
- ufw without the Docker block: Docker ports stay open to the whole lab, so PRX-02 would fail.
- nftables: works, but harder to read for the team.
- Proxmox VM firewall: must be enabled at datacenter level, and a mistake can lock out the Proxmox management interface.

## Consequences
Blocked container traffic is logged with prefix `pp-docker-deny:` (`journalctl -k | grep pp-docker-deny`). The rules trust edge01's IP 10.20.27.121, so that IP must stay fixed (risk R-03).
