# Process dossier

How this environment was built, in order. Each entry: what we did, why, how we checked the layer was ready, what went wrong, and links to commits, ADRs and test IDs. **Write what actually happened**, including failed attempts: that is what this dossier is graded on.

## Build order

| # | Layer | Milestone tag | Ready when |
|---|---|---|---|
| 1 | Proxmox VMs and IP plan | `m2-vm-network` | BASE-01, BASE-02, PVE-01 pass |
| 2 | Host security baseline (SSH, ufw, updates) | `m4-baseline` | MGT-01, BASE-04, BASE-05 pass; listener inventory saved |
| 3 | Docker and Compose | `m4-baseline` | BASE-06 pass; listener inventory after Docker saved |
| 4 | Tailscale, policy, Split DNS | `m6-vpn` | VPN-02, VPN-03, DNS-01 pass |
| 5 | Minecraft | `m7-game` | MC-01, MC-02 pass |
| 6 | Traefik, join page, Jellyfin, map backend | `m8-proxy` | PRX-01/02/03, WEB-01/02 pass |
| 7 | Authentik, enrollment, OIDC | `m9-identity` | IAM-03/04/05, JEL-01/02 pass |
| 8 | Forward auth, MFA, fail-closed | `m10-access` | IAM-01/02, MAP-01/02/03, FAIL-01 pass |
| 9 | Integration, incident report, final matrix | `m11-final` | all tests PASS or explained |

---

## Log

### 1. Proxmox VMs and IP plan

- Date / who: 2026-11-28, Juha
- Status so far: three Debian VMs created and installed (edge01, media01, game01).
- Check 2026-11-28 (`hostname`, `ip -br a`, `ip route`): edge01 10.20.27.121/16, media01 10.20.27.122/16, game01 10.20.27.123/16, all `default via 10.20.0.1 dev ens18`. Interface name `ens18` on all three. Lab DNS 10.20.0.1 (from course Ch6). 
- Proxmox checks (2026-12-07, Juha): host `vmbr0` is `10.20.27.4/24`, default via 10.20.0.
- Why: see [ADR-001](architecture/decisions/ADR-001-debian-minimal.md), [ADR-002](architecture/decisions/ADR-002-ip-plan.md), [resource budget](architecture/resource-budget.md).
- Checks: address check from the Proxmox host (`ping` each address, then `ip neigh`): only .121, .122 and .123 answer, with the MACs of our three VMs; .120 and .124 to .129 do not answer. Resources: see [resource budget](architecture/resource-budget.md) (`PVE-01`).
- Commits / tags: _fill in_

### 2. Host security baseline

- Date / who: 2026-11-28, Juha
- Done so far: personal non-root user with sudo and an SSH key on each VM. Root login over SSH is disabled.
- Check 2026-11-28 `sudo sshd -T`: `permitrootlogin no`, `passwordauthentication no` on all three VMs (BASE-04 config side).
- Repo location on the VMs: `/opt/pixelpeak-groep3`, group `ssh-admins` (setgid, `core.sharedRepository group`) so every admin can work in it, not only the one who cloned it.
- Host firewall (2026-11-28): ufw on all three VMs, default deny incoming, see [host-firewall.md](operations/host-firewall.md). Evidence media01 `sudo ufw status verbose`:
  ```text
  Status: active
  Default: deny (incoming), allow (outgoing), disabled (routed)
  22/tcp                     ALLOW IN    10.20.0.0/16
  22/tcp on tailscale0       ALLOW IN    Anywhere
  41641/udp                  ALLOW IN    Anywhere
  ```
  Second SSH session after enabling: works (no lock-out).
- On 2026-11-30, Arthur opened SSH sessions on edge01, media01 and game01. `hostname` and `whoami` confirmed the intended hosts and the personal admin account. On all three, `timedatectl status` showed `System clock synchronized: yes` and `sudo ufw status verbose` showed an active firewall with default deny incoming. See [MGT-01](testing/acceptance-tests.md#mgt-01), [baseline pre-checks](testing/acceptance-tests.md#baseline-evidence), and the [pre-Docker listener inventory](operations/listeners/before-docker.md).
- Arthur will edit and push from the laptop. VMs can pull over HTTPS from the public repository without a personal token.
- Problem and fix (2026-12-07, Juha): `BASE-04` **failed** at first. A test user outside `ssh-admins` (`pp-test-staff`, valid key) could log in over SSH: `AllowGroups` had never been configured. Fix on all three VMs: `AllowGroups ssh-admins` in `/etc/ssh/sshd_config.d/10-pixelpeak.conf`, `sshd -t`, `systemctl reload ssh`, with a second SSH session open. Retest: admin login works, `pp-test-staff` gets `Permission denied`. `BASE-04` PASS.
- On 2026-11-30, SSH to media01's lab address over NetBird timed out. The later TCP/9999 probe reached `ens18` from a source outside the `10.20.0.0/16` SSH allow range, and UFW logged the drop. The TCP/22 timeout has no matching firewall log in the captured evidence. Disconnecting Tailscale ended the SSH session that was running the listener, so Arthur repeated the test from game01 across the lab network.
- The retest passed with the listener active. The connection from game01 timed out and media01 logged the matching drops on `ens18`. [Baseline evidence](testing/acceptance-tests.md#baseline-evidence)

### 2b. Tailscale nodes (started early, for remote access)

- Date / who: 2026-11-28, Juha
- What we did: added `tagOwners` for `tag:edge`, `tag:media`, `tag:game` to the tailnet policy; installed Tailscale on each VM (`install.sh`, as in course Ch5) and joined with `tailscale up --hostname=<vm> --advertise-tags=tag:<role>` (tags as in Ch6). Laptop joined the same tailnet.
- Result: edge01 100.95.92.24, media01 100.117.86.0, game01 100.74.79.75, all tagged, key expiry disabled (default for tagged nodes). Client 1.104.7.
- Problem and fix: `apt install curl` failed because DNS didn't work. Cause: `nameserver 10.20.0.1` had been added to `/etc/network/interfaces`, which ifupdown ignores, so `/etc/resolv.conf` had no working resolver. Fix: removed the line, wrote `nameserver 10.20.0.1` to `/etc/resolv.conf`. Check: `getent hosts deb.debian.org` returns an address.
- Tailnet policy: the tailnet had no allow-all rule, so nothing was reachable at first. Added grants (see [tailscale-policy](access/tailscale-policy.md)): everyone → edge01 80/443/53, `group:minecraft` → game01 25565, `group:it-admins` → SSH on all three.
- Problem and fix: SSH over Tailscale timed out. The SSH grant used `autogroup:it-admin` (Tailscale's built-in IT-admin role) instead of our `group:it-admins`; fixed.
- Problem and fix: desktop (no NetBird, Tailscale only) still timed out right after joining. `tailscale ping` worked (direct path), `Test-NetConnection 100.95.92.24 -Port 22` later succeeded; SSH works via the Tailscale IP. Lab IPs are not reachable from the desktop, as intended (no subnet router). MagicDNS names don't resolve on the desktop (Tailscale health warning: DNS config locked by another process), so we use an SSH config with the 100.x addresses.
- Evidence MGT-01: IT admin SSH to edge01 over Tailscale from laptop and desktop, 2026-11-28.
- Follow-up: [CoreDNS and split DNS](#4-coredns-and-split-dns).
- Planned (update when done): created one personal admin account per team member with `scripts/add-it-admin.sh` (user + SSH key + groups `sudo`, `ssh-admins`), hardened sshd, set up ufw ([host-firewall.md](operations/host-firewall.md)). First drafted nftables, switched to ufw because the team knows it better; ufw needs an extra Docker block (ADR-003).
- Why: [ADR-003](architecture/decisions/ADR-003-host-firewall.md); assignment 6.1. Temporary wider SSH scope is risk R-01.
- Checks: MGT-01, BASE-03, BASE-04, BASE-05. See the [pre-Docker listener inventory](operations/listeners/before-docker.md).
- Problems and fixes:
- Commits / tags:

### 3. Docker and Compose

- Date / who: 2026-11-30, Arthur.
- What we did: installed Docker Engine and the Compose plugin on all three Debian VMs using Docker's official convenience installer. Compose worked on each VM. See the [installation runbook](operations/installation-runbook.md#3-install-docker-and-compose).
- Why: the installer sets up Docker's apt repository and installs the packages in one step on the lab VMs.
- Problem and fix: `DOCKER-USER` was empty on media01 and game01 after installation. The host-specific rules were already saved in `/etc/ufw/after.rules`. `sudo ufw reload` loaded them on both VMs.
- Evidence: `sudo iptables -S DOCKER-USER` showed the `ens18` rule for edge01, the logging and drop rules on both VMs, and the TCP/25565 exception on game01. End-to-end tests of backend isolation follow service deployment.
- Version check: `sudo docker version --format '{{.Server.Version}}'` returned `29.10.1` on edge01, media01 and game01.
- Smoke test: `docker compose version` returned `v5.8.1` and `sudo docker run --rm hello-world` printed `Hello from Docker!` on all three VMs. [BASE-06](testing/acceptance-tests.md#baseline-evidence) passed.
- Problem and fix (2026-12-07, Juha): `/etc/docker/daemon.json` did not exist on any VM, so container logs had no size limit (disk risk R-06). Added `json-file` with `max-size 10m`, `max-file 3`, restarted Docker and recreated all containers with `docker compose up -d --force-recreate` (log options only apply to new containers). Admins added to the `docker` group.
- Listener comparison: `sudo ss -tulpn` showed the same SSH and Tailscale listeners on all three VMs before and after Docker installation. See the [post-Docker inventory](operations/listeners/after-docker.md).
- Commits / tags:

### 4. CoreDNS and split DNS

- On 2026-11-30, Arthur deployed CoreDNS on edge01 from commit `a60cf3e`. The Corefile serves `pixelpeak.test` on both the lab and Tailscale addresses and returns addresses for the network used to query it. [Installation runbook](operations/installation-runbook.md#4-set-up-coredns-and-tailscale-split-dns)
- From the Windows laptop, direct queries to `100.95.92.24` worked for Jellyfin and Minecraft. The first queries using the normal Windows resolver returned `DNS_ERROR_RCODE_NAME_ERROR` because the restricted nameserver had yet to be added in the Tailscale admin console.
- Arthur added `100.95.92.24` as the restricted nameserver for `pixelpeak.test`. Windows then resolved Jellyfin, the map and Minecraft without a client setting change. [DNS-01](testing/acceptance-tests.md#dns-01)

### 5. Minecraft on game01

- On 2026-11-30, Arthur deployed vanilla Minecraft Java 26.3 from commit `5f9de63`. The container stores the world and Minecraft's own whitelist in a named Docker volume. Admins update the whitelist through the local console pipe while the server is running. [Installation runbook](operations/installation-runbook.md#5-deploy-minecraft-on-game01)
- The approved Java profile joined `mc.pixelpeak.test` over Tailscale and `10.20.27.123:25565` via NetBird. Tailscale was disconnected during the lab-side join, so the test exercised the lab address through the NetBird route. [VPN-02](testing/acceptance-tests.md#vpn-02) and [MC-01](testing/acceptance-tests.md#mc-01)
- A tailnet identity outside `group:minecraft` could not connect to the game port. From a reachable client Minecraft rejected a Java profile outside the whitelist. The lab-side RCON port was unreachable. [VPN-03](testing/acceptance-tests.md#vpn-03) and [MC-02](testing/acceptance-tests.md#mc-02)
- The test block was still present after restarting the Minecraft container and rejoining. The VPN path analysis remains open.

### Lab-side DNS verification

- On 2026-11-30, Arthur connected to the lab through NetBird with Tailscale disconnected. Direct queries to `10.20.27.121` returned the edge01 lab address for all five web names and `10.20.27.123` for Minecraft. [DNS-01](testing/acceptance-tests.md#dns-01)

### 6. Static world map

- On 2026-11-30, Arthur deployed the map backend from commit `8c7bc87`. mcmap 3.0.4 generated an isometric PNG from the lab world. We chose the one-time static export because the assignment calls for a snapshot of a limited explored area. The first render run took about 12 minutes. [Installation runbook](operations/installation-runbook.md#6-generate-and-serve-the-world-map)
- Nginx on game01 serves the PNG on `10.20.27.123:8082`. The request from edge01 succeeded and the request from media01 timed out. The map group, header and fail-closed checks follow the Traefik and Authentik deployment. [MAP-03](testing/acceptance-tests.md#map-03)

### 7. Traefik and join page

- On 2026-12-04, Arthur deployed Traefik on edge01 and the invitation page on media01 from commit `3cc44ec`. Traefik routes `join.pixelpeak.test` to `10.20.27.122:8081` on both entrypoints. [Installation runbook](operations/installation-runbook.md#7-deploy-traefik-and-the-public-join-page)
- From the Windows laptop, the request over NetBird with Tailscale disconnected reached the edge01 lab address and returned HTTP `200` at 19:23:15 CET. With Tailscale enabled, the request using the normal hostname returned HTTP `200` at 19:23:58 CET. Both responses reported `Content-Type: text/html`, `X-Content-Type-Options: nosniff` and `Referrer-Policy: no-referrer`. [WEB-01](testing/acceptance-tests.md#web-01)
- From the same laptop with Tailscale disconnected, direct requests to the join backend (`10.20.27.122:8081`) and the map backend (`10.20.27.123:8082`) timed out after 4009 ms and 4010 ms respectively. [WEB-02](testing/acceptance-tests.md#web-02) and [PRX-03](testing/acceptance-tests.md#prx-03)
- Arthur then ran `Test-NetConnection 10.20.27.121 -Port 8080` from Windows over the NetBird lab route and reported `TcpTestSucceeded: False`. [PRX-03](testing/acceptance-tests.md#prx-03)

### 8. Jellyfin backend

- On 2026-12-04, Arthur tested the Jellyfin backend deployed from commit `4037b01`. From edge01, Jellyfin returned HTTP `200` at `10.20.27.122:8096/health` at 19:45:13 CET. [Installation runbook](operations/installation-runbook.md#8-deploy-the-jellyfin-backend)
- From the Windows laptop, direct connections to the media01 lab address `10.20.27.122:8096` and the Tailscale address `100.117.86.0:8096` timed out after 4008 ms and 4000 ms respectively. The browser setup and playback test follow the Authentik integration. [PRX-02](testing/acceptance-tests.md#prx-02)

### 9. Authentik deployment and groups

- On 2026-12-04, Arthur deployed Authentik 2026.11.0 with PostgreSQL on media01 and pulled the Traefik route on edge01 from commit `3157a14`. During the first boot, Compose reported unhealthy services while the worker was applying database migrations. The admin dashboard subsequently showed one worker and a healthy embedded outpost. [Installation runbook](operations/installation-runbook.md#9-deploy-authentik)
- At 20:24:13 CET, the lab-side request to `http://auth.pixelpeak.test/-/health/ready/` through edge01 returned HTTP `200`. The Windows client's direct probes to media01 on TCP `9000` and `5432` both returned `TcpTestSucceeded: False` via NetBird. [PRX-01](testing/acceptance-tests.md#prx-01) and [PRX-03](testing/acceptance-tests.md#prx-03)
- Arthur signed in as `akadmin` and created all five PixelPeak groups. The group list showed zero members in those groups and no superuser privileges for them. The dashboard reported a server-client time difference greater than five seconds. Clock alignment and test identity enrollment still need verification before the MFA tests. [Groups and enrollment](operations/installation-runbook.md#10-create-the-authentik-groups-and-enrollment-flow)

### 10. Invitation enrollment

- On 2026-12-04, Arthur redeemed an invitation to register `pp-test-pending`. The directory showed all five test identities, listed `pp-test-pending` as an active External user, and showed it as a member of `pp-pending-players`. After enrollment, Authentik denied the External user access to its application dashboard. [IAM-03](testing/acceptance-tests.md#iam-03)
- On 2026-12-05, the initial dummy-token attempt returned Not Found on a different flow slug. The initial expired and reused attempts were refused because the test account was still signed in. Arthur retried on `pixel-peak-enrollment` with a fresh signed-out session for each case. Authentik rejected the expired invitation at 12:34 CET, the consumed invite at 12:39 CET and the dummy token at 12:40 CET. Each showed “Ongeldige uitnodiging/uitnodiging niet gevonden” before registration. [IAM-04](testing/acceptance-tests.md#iam-04)

### 11. Jellyfin browser setup

- On 2026-12-05, Arthur played a 1080p H.264/AAC MP4 during private Jellyfin setup. The browser playback information showed **Direct Play**. The Jellyfin networking page showed `10.20.27.121` in **Bekende proxy's**. Applying the setting after restart and testing playback through Traefik with OIDC remain to be verified. [Jellyfin setup runbook](operations/installation-runbook.md#11-configure-jellyfin-for-authentik)
- On 2026-12-08, Juha confirmed the library "Muziekvideo's" points to `/media` and that `/config/config/network.xml` lists `10.20.27.121` under `KnownProxies`. A restart of `media01-jellyfin-1` applied the setting. The known proxy lets Jellyfin log the real client IP instead of edge01's. The Jellyfin part of the [PRX-01](testing/acceptance-tests.md#prx-01) block came from `edge01/traefik/jellyfin.yml` sitting outside `edge01/traefik/dynamic/`, the only folder Traefik loads. The runbook kept it there on purpose until OIDC was ready.
- Later on 2026-12-08, after the route file was moved into `dynamic/`, searched `http://jellyfin.pixelpeak.test/health` over Tailscale and got HTTP `200`. Playback through Traefik at 11:14 showed **Direct playing**. The activity log shows the effect of the known proxy: earlier sessions through the SSH tunnel via edge01 were logged from `10.20.27.121` (edge01), while the 11:13 login through Traefik was logged from `100.66.166.117`, the laptop's Tailscale address. Chrome DevTools showed the Jellyfin `socket` request upgraded with status `101` (`websocket`), so WebSockets also pass through Traefik. [PRX-01](testing/acceptance-tests.md#prx-01)
- Deviation on 2026-12-08: the Jellyfin route was activated before OIDC, against the planned order in the runbook, so the proxy tests (PRX-01, Direct Play, WebSockets) could run first. Risk: the Jellyfin login page is reachable from the lab and tailnet until OIDC works. Mitigation: only the local break-glass admin exists, with a strong password, and no other local users are created. Decided to keep the route live and finish OIDC the same day. - Juha
- On 2026-12-08, Installed the K0lin fork of the SSO Authentication plugin, version `5.1.1.0`, from `https://raw.githubusercontent.com/k0lin/jellyfin-plugin-sso/manifest-release/manifest.json` ([source](https://github.com/K0lin/jellyfin-plugin-sso)). Jellyfin 12.4 lists it as **Active**. Why this plugin: the original 9p4 plugin was archived in May 2026 and does not load on Jellyfin 12, and the Flowfin fork is only in beta for Jellyfin 12. Lecturer approval wording for chapter 11 §6.8 still to be confirmed. Risk tracked as [R-08](testing/risk-register.md). - Juha

### 12. Jellyfin OIDC with Authentik

- On 2026-12-08, I created the Authentik application `jellyfin` with a Confidential OAuth2 provider, the strict redirect URI `http://jellyfin.pixelpeak.test/sso/OID/redirect/authentik` and one enforced group binding to `pp-media-users`. In the SSO plugin I configured provider `authentik` with endpoint `http://auth.pixelpeak.test/application/o/jellyfin/`, empty admin roles and access to the test library only, and added a **Sign in with Authentik** button to the login disclaimer. The client secret is kept outside Git. - Juha
- Troubleshooting: the first login attempt returned "Error processing request". The Jellyfin log showed `Error loading discovery document … HTTPS required` from the plugin's OIDC client (Duende OidcClient), which refuses plain-HTTP discovery by default. Ticking the HTTPS option did not help at first: `SSO-Auth.xml` contained two provider blocks, the second created by accident, and only that one had `DisableHttps` set to `true`. After the setting was saved on the `authentik` provider and the duplicate removed, the login redirected to Authentik. Lesson: read the container log first and check the stored config, not just the UI. Plain-HTTP OIDC is an accepted lab risk, [R-09](testing/risk-register.md).
- Around 12:04 CET, `akadmin` reused its Authentik session and got **Permission denied** ("Policy binding 'None' returned result 'False'"), so the Authentik admin is not automatically a media user.
- Around 12:07 CET, `pp-test-media` signed in through Authentik in a private window, played `PixelPeak-Test`, and its Jellyfin account cannot manage the server. [JEL-01](testing/acceptance-tests.md#jel-01)
- Around 12:09 CET, `pp-test-playtester` got **Permission denied**. [JEL-02](testing/acceptance-tests.md#jel-02) Around 12:10 CET, `pp-test-pending` was denied with "Interface can only be accessed by internal users". [IAM-05](testing/acceptance-tests.md#iam-05) Around 12:11 CET the Jellyfin user list showed only `pp-test-media` and `root`, so neither denied user got an account.

### 13. Forward auth, MFA and fail-closed

- On 2026-12-08, added the [admin app](../media01/adminapp/app.py) to [media01/compose.yml](../media01/compose.yml) (read-only, unprivileged, port `8080` on the lab address only) and the Traefik files [forward-auth.yml](../edge01/traefik/dynamic/forward-auth.yml), [admin.yml](../edge01/traefik/dynamic/admin.yml) and [map.yml](../edge01/traefik/dynamic/map.yml). Each protected router strips client-supplied `X-Authentik-*` headers before forward auth to the Authentik embedded outpost, and a second router per host passes the outpost callback. The files were first kept in a `staged/` folder outside `dynamic/` and moved in once Authentik was ready. [Runbook §12](operations/installation-runbook.md#12-protect-the-admin-app-and-map-with-forward-auth)
- The TOTP step-up flow `pixelpeak-admin-step-up` comes from a [blueprint](../media01/authentik/blueprints/pixelpeak-admin-step-up.yaml) based on the Chapter 10 course blueprint. The first check showed no flow: the worker had no `/blueprints/custom` mount yet because the containers were not recreated after the Compose change. `sudo docker compose up -d` fixed it (`.env` is only readable by root).
- In Authentik: proxy providers `adminapp` (authorization flow `pixelpeak-admin-step-up`, binding `pp-it-admins`) and `map` (implicit consent, binding `pp-map-viewers`), both in forward-auth single-application mode and assigned to the embedded outpost. `pp-test-it` enrolled a TOTP device. - Juha
- Results, around 14:55–15:13 CET over Tailscale:
  - `pp-test-it` needed password and TOTP and then saw the admin page with its own identity headers; `pp-test-map` was denied. [IAM-01](testing/acceptance-tests.md#iam-01)
  - `pp-test-map` saw the map; `pp-test-media` was denied. [MAP-01](testing/acceptance-tests.md#map-01), [MAP-02](testing/acceptance-tests.md#map-02)
  - Spoofed `X-Authentik-*` headers without a session got `302` to the Authentik login on both hosts. [IAM-02](testing/acceptance-tests.md#iam-02), completing [MAP-03](testing/acceptance-tests.md#map-03)
  - `pp-test-pending` was denied on admin and map. [IAM-05](testing/acceptance-tests.md#iam-05) now passes for all services.
  - All five web hosts route through Traefik. [PRX-01](testing/acceptance-tests.md#prx-01)
  - With the Authentik server stopped: admin and map `500`, join `200`, and the Jellyfin SSO button ended on "Error processing request". After restart Authentik was ready again (`200`). [FAIL-01](testing/acceptance-tests.md#fail-01)

### 14. Final acceptance checks

- On 2026-12-10, Arthur tested Jellyfin with only Tailscale connected. The first health request reached `edge01` at `100.95.92.24` and returned HTTP `502` while `media01` was stopped. After the VM started, the health request returned `200`, `pp-test-media` signed in through Authentik, and the test video played. [VPN-01](testing/acceptance-tests.md#vpn-01)
- Arthur verified that `pp-test-pending` was active and External, with only `pp-pending-players` assigned. The account was already in the expected state. [IAM-06](testing/acceptance-tests.md#iam-06)
- The Windows lab-side client received HTTP `200` from the join page through `edge01`. All seven direct backend and dashboard probes failed, and SSH to each VM's lab address timed out. [SEC-01](testing/acceptance-tests.md#sec-01)
- With the Authentik server stopped, Arthur's existing Jellyfin session could reopen, play and seek through the test video after a hard reload. A fresh SSO attempt showed `Error processing request.` Fresh sign-in and playback succeeded after Authentik restarted. [FAIL-01](testing/acceptance-tests.md#fail-01)
- Arthur deactivated `pp-test-media` in Authentik while the server remained online. The existing Jellyfin session could still play the video after refresh. A fresh sign-in was denied and worked again after reactivation. This result is linked from the Jellyfin account-disable step in the offboarding runbook. [Jellyfin deactivation check](testing/acceptance-tests.md#jellyfin-deactivation-check)
- Arthur then used the local Jellyfin `root` account to disable and re-enable `pp-test-media` for the offboarding test. Refreshing the viewer window signed the user out while disabled. After reactivation, Arthur verified sign-in and playback from the viewer's library. The test record includes a temporary missing-video observation with an unconfirmed cause. [Jellyfin deactivation check](testing/acceptance-tests.md#jellyfin-deactivation-check)
- Arthur removed his connected Java profile from the Minecraft whitelist. The server immediately kicked the player and rejected a new join. Adding the profile back restored access immediately. [Minecraft whitelist removal test](testing/acceptance-tests.md#minecraft-whitelist-removal-and-restoration)
- Arthur verified that the two map test accounts each held a single role. `pp-test-map` in `pp-map-viewers` could view the map. `pp-test-playtester` in `pp-playtesters` was denied by Authentik. [MAP-01](testing/acceptance-tests.md#map-01) and [MAP-02](testing/acceptance-tests.md#map-02)
- Arthur reviewed Authentik's audit events. The event list showed successful Jellyfin and map sign-ins, application authorizations, and an admin update to the `media` user record. For Jellyfin, he added a dry-run binding to record the same membership check as the enforced `pp-media-users` binding. The evaluation for `pp-test-playtester` returned `passing: false` at 20:33:30. [Authentik audit evidence](testing/acceptance-tests.md#authentik-audit-evidence)
- Arthur then signed in as `pp-test-media` in a fresh private window and played the video. The same group check returned `passing: true` at 20:37:33. The original OIDC discovery failure, fix and recovery checks are documented in the [incident report](operations/incident-report.md). [JEL-01](testing/acceptance-tests.md#jel-01)

---

## Sources used

| Source | Used for |
|---|---|
| ufw manual (`man ufw`, `/etc/ufw/after.rules`) | host firewall rules |
| [Docker quick install](https://docs.docker.com/get-docker/engine/) | convenience installer and `hello-world` smoke test |
| Docker docs "Packet filtering and firewalls" | why published ports bypass INPUT (ADR-005) |
| _add more as you go_ | |

## Reflection (week 11)

_What would we do differently? What would we change for production?_
