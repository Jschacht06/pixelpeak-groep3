# PixelPeak Studios: enterprise lab

A small enterprise environment for a fictional game and media studio, built on one Proxmox machine with three Debian VMs. It shows five access patterns where network reachability, authentication, authorization and application-level access are deliberately separate layers.

| Service | Host | How a user gets in |
|---|---|---|
| Jellyfin | `jellyfin.pixelpeak.test` | Tailscale or lab → Traefik (edge01) → Authentik OIDC → media01 |
| Invitation page | `join.pixelpeak.test` | lab or Tailscale → Traefik → static page on media01, no login |
| Admin app | `admin.pixelpeak.test` | Traefik → Authentik forward auth + `pp-it-admins` + TOTP → media01 |
| World map | `map.pixelpeak.test` | Traefik → forward auth + `pp-map-viewers` → game01 |
| Minecraft | `mc.pixelpeak.test:25565` | lab direct, or Tailscale policy (Minecraft group only) → whitelist on game01 |

## Where to start reading

1. [Architecture overview](docs/architecture/overview.md) and [resource budget](docs/architecture/resource-budget.md)
2. [IP plan](docs/network/ip-plan.md) and [zones and access matrix](docs/network/zones-access-matrix.md)
3. [TODO](TODO.md): what is done and what is next (start here when picking up work)
4. [Installation runbook](docs/operations/installation-runbook.md): rebuild the whole lab from scratch (in progress)
5. [Acceptance tests](docs/testing/acceptance-tests.md) and [risk register](docs/testing/risk-register.md)
6. [Process dossier](docs/process-dossier.md) and [incident report](docs/operations/incident-report.md): build history, decisions, and the Jellyfin SSO investigation
7. [Decisions](docs/architecture/decisions/) (ADRs)

## Repository layout

```text
docs/            architecture, network, access, operations, testing, process dossier
proxmox/         VM inventory and Proxmox network plan
edge01/          Traefik, internal DNS, host firewall
media01/         Jellyfin, Authentik, adminapp, join page, host firewall
game01/          Minecraft, world map, host firewall
scripts/         baseline, admin accounts, Docker install, listener inventory
```

## Secrets

No secrets in Git. Each host has a local `.env` (ignored); `.env.example` lists the variables with fictional values. If a secret is ever committed: stop, revoke it, create a new one, and log the incident without repeating the secret.

## Status

| Milestone | Tag | Status |
|---|---|---|
| Baseline, VMs, network, host security (weeks 1 to 4) | `m4-baseline` | SSH, UFW, Docker and Compose in place. Baseline evidence and tests in progress. |
| Tailscale, Split DNS, Minecraft (weeks 5 to 7) | `m7-vpn` | Split DNS and Minecraft access verified. VPN path analysis and the remaining policy checks are pending. |
| Traefik, Jellyfin, join page, map (week 8) | `m8-proxy` | Traefik serves the join page over the lab and Tailscale. Jellyfin and the map backend are running and their direct client connections timed out. The Jellyfin and protected map routes are pending. |
| Authentik, OIDC, forward auth, MFA (weeks 9 to 10) | `m10-identity` | Authentik is running through Traefik and all five test identities exist. Invitation enrollment and rejection tests passed. Service access tests, OIDC and forward auth are pending. |
| Integration, tests, dossier (week 11) | `m11-final` | not started |
