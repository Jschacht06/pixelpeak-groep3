# Architecture overview

## Five access patterns

```text
1 Jellyfin    user → (lab | Tailscale) → edge01 Traefik → media01 Jellyfin ⇄ Authentik (OIDC)
2 Minecraft   lab player → game01:25565            tailnet player → [TS policy: MC group only] → game01:25565 → whitelist
3 Admin app   IT admin → edge01 Traefik → forward auth (pp-it-admins + TOTP) → media01 adminapp
4 Join page   candidate → edge01 Traefik → media01 static page (no login)
5 World map   map viewer → edge01 Traefik → forward auth (pp-map-viewers) → game01 map
```

## Layers and where each is enforced

| Layer | Question it answers | Enforcement point |
|---|---|---|
| Network reachability | Can a packet get there? | Tailscale policy, ufw on each VM (with a Docker block on media01/game01), ports bound to the lab IP only |
| Edge routing | Is this a published route? | Traefik host-based routers on edge01 |
| Authentication | Who are you? | Authentik (password + TOTP for admins) |
| Authorization | May you use this service? | Authentik groups, policy bindings, forward auth |
| Application access | Does the app itself accept you? | Jellyfin user mapping, Minecraft whitelist |
| Management | May you administer the host? | Linux accounts, `ssh-admins` group, SSH keys |

Passing one layer never implies the next one. Example: a playtester on the tailnet reaches Traefik (network OK), can log in to Authentik (authentication OK), but is denied Jellyfin (no `pp-media-users`) and cannot SSH anywhere (no Linux account, Tailscale policy blocks port 22).

## Zones

See [zones and access matrix](../network/zones-access-matrix.md).

_This page grows with each part. Add the final architecture diagram here in week 11._
