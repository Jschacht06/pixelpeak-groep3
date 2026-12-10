# TODO: PixelPeak (groep 3)

One shared list so we always know where we are. Tick a box (`[ ]` → `[x]`) when a task is **done and tested**, put your name behind it, and commit. GitHub shows these as real checkboxes.

**Legend:** `[x]` done · `[ ]` to do · 🚧 someone is working on it (add your name) · test IDs like `PRX-02` refer to [acceptance-tests.md](docs/testing/acceptance-tests.md)

## Where are we?

| Phase | Status |
|---|---|
| 1. VMs and network | ✅ done |
| 2. Host security (SSH, firewall) | ✅ done |
| 3. Docker | ✅ done |
| 4. Tailscale policy + Split DNS | ✅ done (path analysis 2026-12-08) |
| 5. Minecraft + world map | ✅ done (map access tests 2026-12-08) |
| 6. Traefik, join page, Jellyfin | ✅ done (all five routes, PRX-01 2026-12-08) |
| 7. Authentik, enrollment, OIDC | ✅ done (IAM-06 2026-12-08; pending account reset verified 2026-12-10) |
| 8. Forward auth, MFA, fail-closed | ✅ done (2026-12-08) |
| 9. Tests, incident report, dossier, defense | 🟡 in progress (VPN-01 and SEC-01 recorded) |

_Updated 2026-12-10: VPN-01, SEC-01, the IAM-06 follow-ups and both map role checks are recorded. The Jellyfin retest confirmed fresh SSO sign-in and playback for the media user. Authentik logged both outcomes of the group check. The Jellyfin discovery incident report is filed._

---

## 1. VMs and network
- [x] 3 Debian 13 VMs: edge01 `.121`, media01 `.122`, game01 `.123` (all /16, gateway 10.20.0.1) — Juha
- [x] Lab DNS 10.20.0.1 in `/etc/resolv.conf` on all VMs — Juha
- [x] Check the Proxmox host's own IP: `10.20.27.4/24`, lecturer's management interface, left unchanged ([ip-plan.md](docs/network/ip-plan.md)) — Juha
- [x] Free-address check in [ip-plan.md](docs/network/ip-plan.md) — Juha
- [x] Measure CPU / RAM / disk on the Proxmox host → [resource-budget.md](docs/architecture/resource-budget.md) (`PVE-01`) — Juha
- [x] Check [vm-inventory.md](proxmox/vm-inventory.md) matches the real VMs — Juha

## 2. Host security
- [x] Personal non-root admin user with SSH key on every VM — Juha
- [x] SSH: root login off, password login off — Juha
- [x] ufw on all three VMs + Docker block on media01/game01 ([host-firewall.md](docs/operations/host-firewall.md)) — Juha
- [x] Repo shared in `/opt/pixelpeak-groep3` for group `ssh-admins` — Juha
- [x] Teammate: own Linux account + SSH key on every VM via `sudo ./scripts/add-it-admin.sh` (adds `sudo` + `ssh-admins`, and `docker` if installed)
- [x] Arthur: verify SSH access to all three VMs (`MGT-01`)
- [x] Arthur: use the laptop for edits and pushes, and the public GitHub repo for VM pulls
- [x] Test: SSH with a non-admin test user is refused (`BASE-04`): failed first, fixed with `AllowGroups ssh-admins` — Juha
- [x] Verify that UFW blocks lab traffic from game01 to a live TCP/9999 listener on media01 (`BASE-05`) — Arthur
- [x] Time sync OK: `timedatectl` shows synchronized on all VMs (`BASE-03`) — Arthur
- [x] Capture `sudo ss -tulpn` on all three VMs before Docker ([listener inventory](docs/operations/listeners/before-docker.md)) — Arthur

## 3. Docker
- [x] Install Docker Engine and confirm `docker compose` works on all three VMs ([runbook](docs/operations/installation-runbook.md#3-install-docker-and-compose)) — Arthur
- [x] Add admins to the `docker` group, log out/in — Juha
- [x] Verify the saved `DOCKER-USER` block is loaded on media01 and game01 after `sudo ufw reload` — Arthur
- [x] Record Docker Engine version `29.10.1` on all three VMs — Arthur
- [x] Record Compose `v5.8.1` and the successful `hello-world` run on all three VMs (`BASE-06`) — Arthur
- [x] Compare pre- and post-Docker listeners on all three VMs ([comparison](docs/operations/listeners/after-docker.md)) — Arthur
- [x] Docker log rotation: `/etc/docker/daemon.json` was missing, added (10 MB × 3) and containers recreated — Juha

## 4. Tailscale
- [x] Tailscale on all three VMs with tags `tag:edge`, `tag:media`, `tag:game` — Juha
- [x] Policy: IT admins SSH, everyone → edge01 80/443/53, `group:minecraft` → game01 25565 ([tailscale-policy.md](docs/access/tailscale-policy.md)) — Juha
- [x] Teammate joins the tailnet with their **own** account, added to `group:it-admins`
- [x] Decide who is tailnet admin and who is backup admin: Juha owner/admin, Arthur backup ([tailscale-policy.md](docs/access/tailscale-policy.md#tailnet-administration)) - Juha (2026-12-08)
- [x] Test access as a playtester in `group:minecraft` and as a media-only user outside it — Arthur
- [x] Deploy CoreDNS on edge01 with records for jellyfin, auth, admin, join, map and mc — Arthur
- [x] Verify Tailscale split DNS for `pixelpeak.test` ([DNS-01](docs/testing/acceptance-tests.md#dns-01)) — Arthur
- [x] Verify lab DNS for the five web names and Minecraft by querying `10.20.27.121` via NetBird with Tailscale disconnected — Arthur
- [x] Playtester reaches game01:25565 (`VPN-02`) and media-only user cannot (`VPN-03`) — Arthur
- [x] Run the playtester SSH and web authorization checks (`VPN-04`): Arthur temporarily in `group:minecraft` - Arthur, Juha (2026-12-08)
- [x] Put Arthur back in `group:it-admins` and log the temporary change in [tailscale-policy.md](docs/access/tailscale-policy.md) - Juha (2026-12-08)
- [x] Path analysis: direct / relay / DERP with `tailscale ping` + visibility table (week 7): [vpn-path-analysis.md](docs/network/vpn-path-analysis.md) - Juha (2026-12-08)

## 5. Minecraft + world map (game01)
- [x] Deploy Minecraft Java 26.3 via Compose with local EULA acceptance, max 5 players, 2 GB heap / 2.5 GB limit, online mode and whitelist enabled, and RCON disabled — Arthur
- [x] Confirm the world survives a container restart with the named volume — Arthur
- [x] Verify both joins (`MC-01`), denial for an unlisted Java profile, denial for a tailnet non-member, and closed RCON port (`MC-02`) — Arthur
- [x] Generate a static world map and serve it at `10.20.27.123:8082` with a 256 MB web container limit — Arthur
- [x] Fetch the PNG from edge01 and confirm the direct request from media01 times out ([MAP-03](docs/testing/acceptance-tests.md#map-03)) — Arthur
- [x] Confirm a direct request to the map backend from the NetBird lab client times out (`MAP-03`, `PRX-03`) - Arthur
- [x] Complete `MAP-03` with the spoofed identity-header check once the protected route is available - Juha (2026-12-08)

## 6. Traefik + web services
- [x] Deploy Traefik on edge01 and verify the lab and Tailscale join page routes - Arthur
- [x] Serve the join page on media01 (`media01/join-page/index.html`) without login at `join.pixelpeak.test`. Confirm the NetBird client cannot connect directly to the backend port (`WEB-01`, `WEB-02`) - Arthur
- [x] Verify that the NetBird lab client cannot reach the Traefik dashboard port (`PRX-03`) - Arthur
- [x] Verify that the NetBird lab client cannot reach the Authentik or PostgreSQL backend port (`PRX-03`) - Arthur
- [x] Start Jellyfin on media01 from the [runbook](docs/operations/installation-runbook.md#8-deploy-the-jellyfin-backend) and verify backend isolation (`PRX-02`) - Arthur
- [x] Record a Tailscale request to the Authentik route (`PRX-01`): `200` - Juha (2026-12-08)
- [x] Add and verify the Traefik routes for admin / map (`PRX-01`, phase 8) - Juha (2026-12-08)
- [x] Verify Jellyfin browser playback reports Direct Play during private setup - Arthur
- [x] Set Jellyfin Known Proxies to the edge01 lab address `10.20.27.121` - Arthur
- [x] Restart Jellyfin to apply the known proxy setting, confirmed in `/config/config/network.xml` - Juha (2026-12-08)
- [x] Move `edge01/traefik/jellyfin.yml` into `edge01/traefik/dynamic/` (Traefik only loads that folder), then retest `PRX-01`: `/health` returns 200 over Tailscale - Juha (2026-12-08)
- [x] Verify Direct Play through Traefik and the real client IP in the Jellyfin activity log - Juha (2026-12-08)
- [x] Verify WebSockets through Traefik (`/socket` returns 101) - Juha (2026-12-08)
- [x] Add the evidence screenshots to `screenshots/` and link them in [acceptance-tests.md](docs/testing/acceptance-tests.md) (PRX-01, JEL-01, JEL-02, IAM-05, SEC-02; WebSocket API key blacked out) - Juha (2026-12-08)

## 7. Authentik (media01)
- [x] Deploy the Authentik server, worker and private PostgreSQL network using the [runbook](docs/operations/installation-runbook.md#9-deploy-authentik) - Arthur
- [x] Create `pp-pending-players`, `pp-playtesters`, `pp-map-viewers`, `pp-media-users` and `pp-it-admins` - Arthur
- [x] Create the five test users (pending, playtester, media, map, IT) - Arthur
- [x] Verify that valid invitation enrollment adds the new user to `pp-pending-players` (`IAM-03`) - Arthur
- [x] Verify that invalid, expired and reused invitations are refused (`IAM-04`) - Arthur
- [x] Pending user has no access anywhere (`IAM-05`): Jellyfin, Minecraft, map and admin verified - Juha (2026-12-08)
- [x] Jellyfin OIDC via SSO plugin, only `pp-media-users` (`JEL-01`, `JEL-02`) - Juha (2026-12-08)
- [x] Confirm the Jellyfin user list has no `pp-test-playtester` or `pp-test-pending` account (`JEL-02`, `IAM-05`) - Juha (2026-12-08)
- [x] Break-glass local Jellyfin admin (password NOT in Git): [break-glass.md](docs/access/break-glass.md) - Juha (2026-12-08)
- [x] Lifecycle doc: invited → pending → approved → deactivated: [enrollment-lifecycle.md](docs/access/enrollment-lifecycle.md) - Juha (2026-12-08)
- [x] Test approval and offboarding of a test user (`IAM-06`) - Juha (2026-12-08)
- [x] Confirm `pp-test-pending` is active again and only in `pp-pending-players` after `IAM-06`. The account was already in the expected state. - Arthur (2026-12-10)

## 8. Forward auth + MFA
- [x] Admin app (`media01/adminapp/app.py`) via forward auth, only `pp-it-admins` + TOTP (`IAM-01`) - Juha (2026-12-08)
- [x] Map via forward auth, only `pp-map-viewers` (`MAP-01`, `MAP-02`) - Juha (2026-12-08)
- [x] Header spoofing test (`IAM-02`, also completes `MAP-03`) - Juha (2026-12-08)
- [x] Authentik down → protected routes closed, join page still up (`FAIL-01`) - Juha (2026-12-08)

## 9. Finish
- [x] Record `VPN-01`: Jellyfin health, Authentik sign-in and playback over Tailscale - Arthur (2026-12-10)
- [x] Record `SEC-01`: public join page reachable, direct backend and dashboard probes fail, SSH times out - Arthur (2026-12-10)
- [x] Record what happens to an existing Jellyfin session during an Authentik outage ([FAIL-01](docs/testing/acceptance-tests.md#fail-01)) - Arthur (2026-12-10)
- [x] Check existing Jellyfin sessions and fresh SSO sign-ins after deactivating the media test account ([Jellyfin deactivation check](docs/testing/acceptance-tests.md#jellyfin-deactivation-check)) - Arthur (2026-12-10)
- [x] Verify that disabling the test user in Jellyfin ends the existing viewer session on refresh ([Jellyfin deactivation check](docs/testing/acceptance-tests.md#jellyfin-deactivation-check)) - Arthur (2026-12-10)
- [x] Verify that Minecraft whitelist removal kicks the connected player and blocks rejoining until the profile is restored ([IAM-06 follow-up](docs/testing/acceptance-tests.md#minecraft-whitelist-removal-and-restoration)) - Arthur (2026-12-10)
- [x] Record the map viewer result and confirm a playtester-only account is denied the world map ([MAP-01](docs/testing/acceptance-tests.md#map-01), [MAP-02](docs/testing/acceptance-tests.md#map-02)) - Arthur (2026-12-10)
- [x] Record Authentik audit evidence for successful sign-ins, application authorizations and an admin user update ([audit evidence](docs/testing/acceptance-tests.md#authentik-audit-evidence)) - Arthur (2026-12-10)
- [x] Record the playtester's failed Jellyfin group evaluation in Authentik Events ([audit evidence](docs/testing/acceptance-tests.md#authentik-audit-evidence)) - Arthur (2026-12-10)
- [x] Verify fresh Jellyfin sign-in and playback as `pp-test-media` with both the enforced and dry-run group bindings active ([JEL-01](docs/testing/acceptance-tests.md#jel-01)) - Arthur (2026-12-10)
- [ ] All tests in [acceptance-tests.md](docs/testing/acceptance-tests.md) filled in with date, tester, result, evidence
- [x] Incident report covering Jellyfin SSO discovery across DNS, Traefik, Authentik and the Jellyfin plugin ([incident report](docs/operations/incident-report.md))
- [ ] Installation runbook (full rebuild guide) → [installation-runbook.md](docs/operations/installation-runbook.md) — Juha, from own notes
- [ ] Process dossier complete + reflection ([process-dossier.md](docs/process-dossier.md))
- [x] Final architecture diagram in [overview.md](docs/architecture/overview.md)
- [x] Record each team member's contributions with links to commits and acceptance tests ([contributions.md](docs/team/contributions.md))
- [ ] Review the contribution overview together and add individual reflections ([contributions.md](docs/team/contributions.md#reflection-per-member))
- [ ] Risk register up to date ([risk-register.md](docs/testing/risk-register.md))
- [ ] Repo check: no passwords, tokens, invite links, e-mails or media files in Git
- [ ] Git tag per milestone
- [ ] Defense prep: both of us can explain the whole chain (Jellyfin + Minecraft) and run a negative test live
