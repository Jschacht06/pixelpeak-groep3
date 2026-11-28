# Risk register

| ID | Risk | Likelihood | Impact | Mitigation | Owner | Status |
|---|---|---|---|---|---|---|
| R-01 | SSH temporarily allowed from the whole lab /16 during phase 1 | medium | medium | key-only, `AllowGroups ssh-admins`, no root; narrow to Tailscale + Proxmox host in part 2 | | open |
| R-02 | All VMs share one L2 segment; a host firewall mistake exposes backends | medium | high | ufw default deny on every VM plus the Docker block, bind ports to lab IP, negative tests PRX-02/03 after every change | | open |
| R-03 | Backend trust depends on edge01's IP (10.20.27.121) | low | high | static IP, documented in ADR-002; re-run PRX tests after any IP change | | open |
| R-04 | RAM pressure on media01 (Authentik + Jellyfin) causes OOM | medium | medium | container memory limits, measure during PVE-01 | | open |
| R-05 | Secret committed to Git | low | high | `.gitignore`, `.env.example`, review before each push; incident procedure in README | | open |
| R-06 | Proxmox host disk fills (ISO, snapshots, logs) | medium | high | max one snapshot per VM, Docker log rotation, check 15 GB free each milestone | | open |
| R-07 | Single Authentik instance is a single point of failure for web logins | high (by design) | medium | documented fail-closed behaviour (FAIL-01), break-glass Jellyfin account | | accepted |
