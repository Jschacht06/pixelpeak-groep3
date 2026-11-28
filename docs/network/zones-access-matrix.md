# Zones and access matrix

## Zones

| Zone | Members in this lab | How we identify it |
|---|---|---|
| Guest | any lab device that is not on the tailnet and has no account | source in 10.20.0.0/16, no Authentik session |
| Staff | employees (`pp-media-users`) | Tailscale user + Authentik group |
| IT | admin workstations (`pp-it-admins`, Linux group `ssh-admins`) | Tailscale group `group:it-admins` + SSH key |
| Playtesters | `pp-playtesters`, Tailscale `group:minecraft` | Tailscale group + whitelist |
| DMZ/edge | edge01 (Traefik, DNS) | 10.20.27.121, `tag:edge` |
| Media services | media01 (Jellyfin, Authentik, adminapp, join page) | 10.20.27.122, `tag:media` |
| Game | game01 (Minecraft, map backend) | 10.20.27.123, `tag:game` |
| Management | SSH on all VMs, Authentik admin UI, Traefik dashboard, Proxmox UI | |

"Public" in this lab means: any test client in 10.20.0.0/16 without Tailscale or Authentik login.

## Access matrix

Default for anything not listed: **deny by omission**.

| # | Source | Destination | Proto/port | Action | Reason | Enforcement point | Test |
|---|---|---|---|---|---|---|---|
| F01 | any lab client | edge01 | TCP 80/443 | allow | single web entry point | edge01 ufw | WEB-01, PRX-01 |
| F02 | any tailnet user | edge01 | TCP 80/443, UDP/TCP 53 | allow | remote web access + Split DNS; no app rights | Tailscale policy | VPN-01, DNS-01 |
| F03 | edge01 | media01 | TCP 8096, 9000, 8080, 8081 | allow | Traefik → backends | media01 ufw Docker block | PRX-01 |
| F04 | any client except edge01 | media01 | TCP 8096 | deny | Jellyfin only via Traefik | media01 ufw Docker block + bind to lab IP | PRX-02 |
| F05 | any client except edge01 | media01 | TCP 9000, 8080, 8081 | deny | backends not public | media01 ufw Docker block | PRX-03, WEB-02 |
| F06 | edge01 | game01 | TCP 8082 | allow | Traefik → map | game01 ufw Docker block | MAP-01 |
| F07 | any client except edge01 | game01 | TCP 8082 | deny | map backend not public, no header trust | game01 ufw Docker block | MAP-03 |
| F08 | lab client | game01 | TCP 25565 | allow | local play (whitelist decides) | game01 ufw Docker block (25565 open) + whitelist | MC-01 |
| F09 | tailnet `group:minecraft` | game01 (`tag:game`) | TCP 25565 | allow | external playtesters | Tailscale policy + whitelist | VPN-02, MC-01 |
| F10 | tailnet user not in `group:minecraft` | game01 | TCP 25565 | deny | media-only users don't play | Tailscale policy | VPN-03, MC-02 |
| F11 | any | game01 | TCP 25575 (RCON) | deny | RCON disabled | server.properties + not published + ufw | MC-02 |
| F12 | IT admin | all VMs | TCP 22 | allow | management | Tailscale policy, ufw, sshd `AllowGroups` + keys | MGT-01 |
| F13 | staff, playtester, guest | all VMs | TCP 22 | deny | no management for users | Tailscale policy, sshd | SEC-02, VPN-04 |
| F14 | Authentik server/worker | PostgreSQL | TCP 5432 | allow | IdP database | Docker internal network | PRX-03 |
| F15 | any other container or host | PostgreSQL | TCP 5432 | deny | database never published | not published, separate network | PRX-03 |
| F16 | guest | media01, game01 (except 25565), management | any | deny | guest isolation | ufw, Tailscale | SEC-01 |
| F17 | non-IT user | Traefik dashboard, Authentik admin UI | HTTP | deny | management interfaces | dashboard not exposed; Authentik admin permissions | SEC-02, PRX-03 |
| F18 | tailnet users | media01, game01 Tailscale IPs | any (except F09, F12) | deny | tailnet membership ≠ access to all nodes | Tailscale policy | VPN-04 |

_Phase 1 note:_ until Tailscale is configured, F12 is temporarily wider (SSH from the whole lab /16, still key-only and `ssh-admins` only). Tracked as risk R-01, closed in part 2.
