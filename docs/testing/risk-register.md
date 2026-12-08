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
| R-08 | Jellyfin SSO relies on a third-party community fork (K0lin `jellyfin-plugin-sso` 5.1.1.0); the original 9p4 plugin is archived | medium | medium | watch the fork for updates and security fixes, re-test JEL-01/02 after each Jellyfin or plugin update, Authentik group binding stays the real gate, break-glass local Jellyfin admin via SSH tunnel | Juha | open |
| R-09 | OIDC between Jellyfin and Authentik runs over plain HTTP (`DisableHttps` on the SSO plugin), so tokens and the client secret are not TLS-protected | medium | high | traffic stays on the lab LAN or the WireGuard-encrypted tailnet; production needs TLS on Traefik and `DisableHttps` off | Juha | accepted (lab) |
