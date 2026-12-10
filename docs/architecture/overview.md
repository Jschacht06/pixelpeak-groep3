# Architecture overview

## Lab topology

The three Debian VMs share the Proxmox `vmbr0` bridge. Lab clients use the VM lab addresses, while Tailscale clients use the tailnet addresses. CoreDNS returns the addresses for the network that receives the DNS query. [VM inventory](../../proxmox/vm-inventory.md) · [IP plan](../network/ip-plan.md)

```mermaid
flowchart TB
    labClient["Lab clients"]
    tailnetClient["Tailscale clients"]

    subgraph proxmox["Proxmox lab host · vmbr0 · 10.20.0.0/16"]
        subgraph edge["edge01 · 10.20.27.121"]
            proxy["Traefik"]
            dns["CoreDNS"]
        end
        subgraph media["media01 · 10.20.27.122"]
            joinPage["Join page"]
            jellyfin["Jellyfin"]
            auth["Authentik · embedded outpost"]
            adminApp["Admin app"]
            db[("PostgreSQL · private Docker network")]
        end
        subgraph game["game01 · 10.20.27.123"]
            mapSite["World map"]
            minecraft["Minecraft Java · whitelist"]
        end
    end

    labClient -->|"HTTP 80"| proxy
    labClient -->|"TCP 25565"| minecraft
    tailnetClient -->|"HTTP 80"| proxy
    tailnetClient -->|"Split DNS 53"| dns
    tailnetClient -->|"TCP 25565 · group:minecraft"| minecraft
    proxy -->|"HTTP 8081"| joinPage
    proxy -->|"HTTP 8096"| jellyfin
    proxy -->|"HTTP 9000 · auth route and forward auth"| auth
    proxy -->|"HTTP 8080 · forward auth required"| adminApp
    proxy -->|"HTTP 8082 · forward auth required"| mapSite
    jellyfin -.->|"OIDC issuer via Traefik"| auth
    auth -->|"TCP 5432"| db
```

Traefik publishes the web routes on HTTP port `80` on both networks. CoreDNS serves `pixelpeak.test` on the `edge01` lab and tailnet addresses. Docker firewall rules restrict direct client access to the application backends, with TCP `25565` open for lab-side Minecraft. Authentik's PostgreSQL port is confined to its Docker network. [Host firewall](../operations/host-firewall.md) · [Tailscale policy](../access/tailscale-policy.md)

## Five access patterns

| Service | Path | Access check |
|---|---|---|
| `jellyfin.pixelpeak.test` | Traefik → Jellyfin on `media01` | Jellyfin starts OIDC sign-in at `auth.pixelpeak.test`. Authentik requires `pp-media-users`. |
| `mc.pixelpeak.test:25565` | Lab or Tailscale → Minecraft on `game01` | Tailscale requires `group:minecraft` for the remote path. Minecraft checks the Java profile against its whitelist on both paths. |
| `admin.pixelpeak.test` | Traefik → admin app on `media01` | Authentik forward auth requires `pp-it-admins` and TOTP. |
| `join.pixelpeak.test` | Traefik → static join page on `media01` | Public within the lab. Enrollment is a separate action in Authentik and requires a valid invitation. |
| `map.pixelpeak.test` | Traefik → world map on `game01` | Authentik forward auth requires `pp-map-viewers`. |

## Layers and where each is enforced

| Layer | Question it answers | Enforcement point |
|---|---|---|
| Network reachability | Can a packet get there? | Tailscale policy, UFW on each VM, Docker firewall rules on `media01` and `game01`, and service-specific IP and port bindings |
| Edge routing | Is this a published route? | Traefik host-based routers on edge01 |
| Authentication | Who are you? | Authentik (password + TOTP for admins) |
| Authorization | May you use this service? | Authentik groups, policy bindings, forward auth |
| Application access | Does the app itself accept you? | Jellyfin user mapping, Minecraft whitelist |
| Management | May you administer the host? | Linux accounts, `ssh-admins` group, SSH keys |

Passing one layer never implies the next one. Example: a playtester on the tailnet reaches Traefik (network OK), can log in to Authentik (authentication OK), but is denied Jellyfin (no `pp-media-users`) and cannot SSH anywhere (no Linux account, Tailscale policy blocks port 22).

## Zones

See [zones and access matrix](../network/zones-access-matrix.md).
