# Acceptance tests

One central matrix. Every test records: date and tester, preconditions and identity used, action, expected result, actual result, status (`PASS` / `FAIL` / `BLOCKED` / `PARTIAL`; `PARTIAL` = part of the test passed, the rest depends on a later phase), short redacted evidence, issue link on deviation. A screenshot without this context is not evidence.

## Summary

| ID | Type | Test | Part | Status | Last run |
|---|---|---|---|---|---|
| [PVE-01](#pve-01) | resource | the three VMs stay within CPU, RAM and disk budget | 1 | PASS | 2026-12-07 |
| [SEC-01](#sec-01) | negative | Guest reaches no internal or management zone | 2 | not run | |
| [SEC-02](#sec-02) | negative | Staff or playtester cannot reach a management interface | 2 | PASS | 2026-12-08 |
| [MGT-01](#mgt-01) | positive | an IT admin reaches the intended VM via SSH | 1 | PASS | 2026-11-30 |
| [VPN-01](#vpn-01) | positive | media user reaches Jellyfin via Traefik over Tailscale and still has to pass Authentik | 2 | not run | |
| [VPN-02](#vpn-02) | positive | playtester reaches the Tailscale node of game01 on TCP/25565 | 2 | PASS | 2026-11-30 |
| [VPN-03](#vpn-03) | negative | media-only user does not reach Minecraft | 2 | PASS | 2026-11-30 |
| [VPN-04](#vpn-04) | layered | playtester reaches the proxy but Authentik denies Jellyfin; SSH refuses without valid account and key | 2 | PASS | 2026-12-08 |
| [DNS-01](#dns-01) | positive | Jellyfin, map and Minecraft resolve correctly via Split DNS | 2 | PASS | 2026-11-30 |
| [PRX-01](#prx-01) | positive | Traefik routes Jellyfin, Authentik, admin, join and map correctly | 3 | PASS | 2026-12-08 |
| [PRX-02](#prx-02) | negative | Jellyfin port 8096 not directly reachable for end users | 3 | PASS | 2026-12-04 |
| [PRX-03](#prx-03) | negative | database, join and map backend ports and Traefik dashboard not broadly reachable | 3 | PASS | 2026-12-04 |
| [WEB-01](#web-01) | positive | join page reachable without login from the lab side and via Tailscale | 3 | PASS | 2026-12-04 |
| [WEB-02](#web-02) | segmentation | join page runs on media01 and only edge01 reaches its backend port | 3 | PASS | 2026-12-04 |
| [JEL-01](#jel-01) | positive | allowed user logs in via OIDC and plays a test file | 3 | PASS | 2026-12-08 |
| [JEL-02](#jel-02) | negative | playtester without media group gets no Jellyfin access | 3 | PASS | 2026-12-08 |
| [IAM-01](#iam-01) | MFA | admin app requires IT group and TOTP | 3 | PASS | 2026-12-08 |
| [IAM-02](#iam-02) | negative | self-supplied identity header does not bypass forward auth | 3 | PASS | 2026-12-08 |
| [IAM-03](#iam-03) | enrollment | valid time-limited invitation creates an account in pp-pending-players | 3 | PASS | 2026-12-04 |
| [IAM-04](#iam-04) | negative | invalid, expired or reused invitation is refused | 3 | PASS | 2026-12-05 |
| [IAM-05](#iam-05) | least privilege | pending account gets no Jellyfin, map, Minecraft or admin rights | 3 | PASS | 2026-12-08 |
| [IAM-06](#iam-06) | lifecycle | approval and offboarding change only the intended group, VPN and whitelist rights | 3 | PASS | 2026-12-08 |
| [MAP-01](#map-01) | positive | member of pp-map-viewers sees the generated map on game01 via Traefik | 3 | PASS | 2026-12-08 |
| [MAP-02](#map-02) | negative | logged-in user without pp-map-viewers is denied | 3 | PASS | 2026-12-08 |
| [MAP-03](#map-03) | segmentation | map backend on game01 not directly reachable and trusts no supplied identity header | 3 | PASS | 2026-12-08 |
| [FAIL-01](#fail-01) | outage | new Jellyfin login, admin app and map fail safe when IdP/outpost is down; join page stays up | 3 | PASS | 2026-12-08 |
| [MC-01](#mc-01) | positive | allowed and whitelisted playtester can join Minecraft | 2 | PASS | 2026-11-30 |
| [MC-02](#mc-02) | negative | non-allowed external user cannot reach Minecraft via Tailscale and RCON is unreachable | 2 | PASS | 2026-11-30 |

## Pre-checks (part 1, not in the mandatory list but proof a layer is ready)

| ID | Test | Expected |
|---|---|---|
| BASE-01 | each VM pings the gateway and the other two VMs | replies |
| BASE-02 | `apt-get update` and `getent hosts deb.debian.org` work on each VM | OK |
| BASE-03 | `timedatectl` shows `System clock synchronized: yes` | yes |
| BASE-04 | SSH with password, as root, or as a user outside `ssh-admins` is refused | `Permission denied (publickey)` |
| BASE-05 | a port that is not allowed (e.g. a test listener `nc -l 9999` on media01) is not reachable from the lab | timeout (ufw blocks it) |
| BASE-06 | the `docker compose` plugin reports its version and `hello-world` runs | OK |

### Baseline evidence

- `BASE-03` PASS on 2026-11-30 (Arthur). `timedatectl status` showed `System clock synchronized: yes` and `NTP service: active` on edge01, media01 and game01.
- `BASE-04` configuration checked on 2026-11-28 (Juha). `sudo sshd -T` showed root and password login disabled on all three VMs.
- `BASE-04` FAIL on 2026-12-07 (Juha): non-admin test user `pp-test-staff` with a valid key could log in on media01, because `AllowGroups` was not set. Fixed with `AllowGroups ssh-admins` on all three VMs. Retest PASS on 2026-12-07: admin login works, `pp-test-staff` gets `Permission denied (publickey)`.
- `BASE-05` PASS on 2026-11-30 (Arthur). With `nc -l 10.20.27.122 9999` running on media01, game01 ran `timeout --verbose 3s bash -c 'true > /dev/tcp/10.20.27.122/9999'`. The connection timed out. At 17:19 CET, media01 logged three blocked SYNs on `ens18` from `10.20.27.123` to `10.20.27.122:9999`. Redacted kernel log excerpt with other fields omitted: `[UFW BLOCK] IN=ens18 SRC=10.20.27.123 DST=10.20.27.122 PROTO=TCP DPT=9999 SYN`. Arthur stopped the listener with Ctrl+C after the test.
- `BASE-06` PASS on 2026-11-30 (Arthur). On edge01, media01 and game01, `sudo docker version --format '{{.Server.Version}}'` returned `29.10.1`, `docker compose version` returned `v5.8.1`, and `sudo docker run --rm hello-world` printed `Hello from Docker!`.
- Arthur captured the listeners on 2026-11-30. The [pre-Docker inventory](../operations/listeners/before-docker.md) and [post-Docker inventory](../operations/listeners/after-docker.md) matched on all three VMs.

## Test records

### PVE-01

- Date / tester: 2026-12-07, Juha
- Preconditions / identity: root shell on the Proxmox host; Minecraft, Jellyfin, Authentik and Traefik running
- Action: `qm list`, `qm config <id>`, `free -h`, `nproc`, `pvesm status`
- Expected: VMs together ≤ 5 vCPU and fit in host RAM without swap; ≥ 15 GB storage free
- Actual: 1 + 2 + 2 = 5 vCPU, 1536 + 5632 + 3584 MB = 10.5 GiB fixed RAM (balloon 0); host 11 GiB used of 13 GiB, 1.9 GiB available, no swap; `local-zfs` 53.6 GB free (23 % used)
- Status: PASS
- Evidence: see [resource budget](../architecture/resource-budget.md#measurements)
- Issue: host has 13 GiB RAM instead of the 15 GB in the assignment; margin is small, watch it during Jellyfin playback

### SEC-01

- Date / tester:
- Preconditions / identity:
- Action:
- Expected:
- Actual:
- Status:
- Evidence:
- Issue:

### SEC-02

- Date / tester: 2026-12-08 around 13:22 CET, Juha.
- Preconditions / identity: Authentik account `pp-test-playtester` (External user in `pp-playtesters`) in a private window. For the dashboard check, the Windows laptop over Tailscale (`100.66.166.117`). This is an IT admin device, so it has more tailnet rights than a playtester.
- Action: open `http://auth.pixelpeak.test/if/admin/` and sign in as `pp-test-playtester`. Run `Test-NetConnection 100.95.92.24 -Port 8080` against the Traefik dashboard port on edge01.
- Expected: no access to the Authentik admin interface and no connection to the Traefik dashboard.
- Actual:
  - Authentik showed **Permission denied** with "Interface can only be accessed by internal users".
  - TCP 8080 on edge01 returned `TcpTestSucceeded: False` via the Tailscale interface. The tailnet policy only opens TCP 80, 443 and 53 on edge01 for everyone, plus 22 for IT admins. The port is closed even from an IT admin device, so it is closed for staff and playtesters too.
  - The lab side was already covered in [PRX-03](#prx-03).
- Status: PASS.
- Evidence: [denial for `pp-test-playtester` on the admin interface](<../../screenshots/Screenshot 2026-12-08 132123.png>). The PowerShell output is quoted above.
- Issue:

### MGT-01

- Date / tester: 2026-11-30, Arthur. Earlier check on 2026-11-28 by Juha.
- Preconditions / identity: personal non-root IT admin accounts with SSH keys.
- Action: connect to the three VMs over SSH, then run `hostname` and `whoami` in each session. Juha's earlier check used the Tailscale address of edge01.
- Expected: the administrator gets a shell on each intended VM under their personal account.
- Actual: Arthur reached edge01, media01 and game01 as `arthur`. Juha previously reached edge01 from both laptop and desktop over Tailscale.
- Status: PASS.
- Evidence: `hostname` returned `edge01`, `media01` and `game01` in the respective sessions. `whoami` returned `arthur` on all three. See the [process dossier](../process-dossier.md#2-host-security-baseline).

### VPN-01

- Date / tester:
- Preconditions / identity:
- Action:
- Expected:
- Actual:
- Status:
- Evidence:
- Issue:

### VPN-02

- Date / tester: 2026-11-30, Arthur.
- Preconditions / identity: playtester in `group:minecraft`, connected to the PixelPeak tailnet and using an approved Minecraft Java profile.
- Action: join `mc.pixelpeak.test` using Minecraft Java 26.3.
- Expected: the client reaches `game01` at `100.74.79.75:25565`.
- Actual / evidence: the playtester joined the world over Tailscale. [MC-01](#mc-01)
- Status: PASS.

### VPN-03

- Date / tester: 2026-11-30, Arthur.
- Preconditions / identity: media-only tailnet identity outside `group:minecraft`. The Minecraft server is reachable by an approved playtester.
- Action: run `Test-NetConnection 100.74.79.75 -Port 25565`.
- Expected: the tailnet policy denies the TCP connection.
- Actual / evidence: `TcpTestSucceeded` was `False`.
- Status: PASS.

### VPN-04

- Date / tester: 2026-12-08, 12:29 to 12:52 CET, Arthur on his Windows device, policy change by Juha.
- Preconditions / identity: no separate playtester tailnet account exists, so around 12:28 CET Juha temporarily moved Arthur's tailnet login out of `group:it-admins` into `group:minecraft`, which matches the playtester policy. Juha stayed in `group:it-admins`. Arthur's Tailscale address is `100.82.20.122`.
- Action: from Arthur's device, test TCP 22 on edge01, media01 and game01, `http://jellyfin.pixelpeak.test/health`, and TCP 25565 on game01. For the Authentik layer see [JEL-02](#jel-02).
- Expected: the proxy and Minecraft are reachable. SSH to all three VMs is refused. Authentik denies Jellyfin.
- Actual:
  - edge01 `100.95.92.24:22`: `TcpTestSucceeded: False` via the Tailscale interface.
  - game01 `100.74.79.75:22`: `False` via Tailscale.
  - media01 `100.117.86.0:22`: `False`. Windows sent this probe over Wi-Fi (source `10.195.250.4`), not Tailscale. The playtester policy grants nothing on `tag:media`, so the tailnet gives this client no path to media01.
  - `http://jellyfin.pixelpeak.test/health`: `200`.
  - game01 `100.74.79.75:25565`: `TcpTestSucceeded: True`.
  - Authentik denied `pp-test-playtester` for Jellyfin ([JEL-02](#jel-02)).
  - Ping to edge01 and game01 succeeded. Tailscale allows ICMP to a node once any port on it is allowed. This is not an extra opening.
- Status: PASS.
- Evidence: Arthur's PowerShell output (in the project chat). The policy screenshot shows `group:it-admins` with Juha only and `group:minecraft` with Juha and Arthur during the test.
- Issue: none. Afterwards Juha restored Arthur to `group:it-admins` and Arthur's SSH to edge01 worked again (see the [tailscale-policy.md](../access/tailscale-policy.md) change log).

### DNS-01

- Date / tester: 2026-11-30, Arthur.
- Preconditions / identity: Windows laptop connected to the PixelPeak tailnet. CoreDNS running on edge01 and `100.95.92.24` configured as the restricted nameserver for `pixelpeak.test`.
- Action: run `Resolve-DnsName` for the three names with `-Type A -DnsOnly -NoHostsFile` and without a `-Server` override.
- Expected: Jellyfin and map return the edge01 Tailscale address. Minecraft returns the game01 Tailscale address.
- Actual / evidence: `jellyfin.pixelpeak.test` and `map.pixelpeak.test` both returned `100.95.92.24`. `mc.pixelpeak.test` returned `100.74.79.75`. All three were A records with a 60-second TTL.
- Lab-side evidence: with NetBird connected and Tailscale disconnected, Arthur queried CoreDNS directly at `10.20.27.121`. Jellyfin, Authentik, admin, join and map all returned `10.20.27.121`. Minecraft returned `10.20.27.123`. All six were A records with a 60-second TTL.
- Status: PASS for tailnet split DNS and direct queries to the lab DNS listener.
- Issue: the initial attempt returned `DNS_ERROR_RCODE_NAME_ERROR`. Adding the missing restricted nameserver fixed it. [Process dossier](../process-dossier.md#4-coredns-and-split-dns)

### PRX-01

- Date / tester: 2026-12-04, Arthur.
- Preconditions / identity: Traefik, the join page and Authentik are running. The join page requires no application login. The Authentik browser check used `akadmin`.
- Action: request the join page through Traefik using the lab address and the normal hostname with Tailscale enabled. From Windows, run `curl.exe --noproxy "*" --resolve auth.pixelpeak.test:80:10.20.27.121 -fsi http://auth.pixelpeak.test/-/health/ready/` for the Authentik lab route. Sign in to the Authentik admin interface through its configured hostname. See [WEB-01](#web-01).
- Expected: all five web hosts route through Traefik to the intended service.
- Actual / evidence: `join.pixelpeak.test` returned HTTP `200` on both access paths. The Authentik readiness request returned HTTP `200` with `X-Powered-By: authentik` on the lab route, and Arthur opened the admin dashboard through `auth.pixelpeak.test`. [Authentik deployment log](../process-dossier.md#9-authentik-deployment-and-groups)
- Status: BLOCKED. A separate Tailscale request to Authentik is pending, along with deployment and verification of the Jellyfin, admin and protected map routes.
- Retest 2026-12-08 / tester: Juha, Windows laptop over Tailscale, local Jellyfin admin.
- Cause of the Jellyfin block: `edge01/traefik/jellyfin.yml` sat outside `edge01/traefik/dynamic/`, the only folder the Traefik file provider loads. It was moved into [dynamic/](../../edge01/traefik/dynamic/jellyfin.yml).
- Actual / evidence: `curl.exe -s -o NUL -w "%{http_code}" http://jellyfin.pixelpeak.test/health` returned `200`. Playback at 11:14 through `jellyfin.pixelpeak.test` showed **Direct playing** in the session info. The Jellyfin activity log recorded the 11:13 login from `100.66.166.117`, the laptop's Tailscale address, while earlier sessions (2026-12-05 and 11:02 CET, both through the SSH tunnel via edge01) showed only `10.20.27.121` (edge01). In Chrome DevTools the Jellyfin `socket` request returned status `101` with type `websocket` and stayed open. Screenshots: [activity log, client IP before and after](<../../screenshots/Screenshot 2026-12-08 111711.png>), [playback info "Direct playing"](<../../screenshots/Screenshot 2026-12-08 133643.png>) (captured again at 13:36 CET), [DevTools WebSocket `101` with the API key blacked out](<../../screenshots/Screenshot 2026-12-08 111952.png>). [Process dossier](../process-dossier.md#11-jellyfin-browser-setup)
- Authentik over Tailscale, 2026-12-08 around 12:25 CET, Juha: `curl.exe -s -o NUL -w "%{http_code}" http://auth.pixelpeak.test/-/health/ready/` from the Windows client returned `200`. `Resolve-DnsName auth.pixelpeak.test -DnsOnly` returned `100.95.92.24` (edge01 Tailscale address, TTL 60), confirming the Tailscale path.
- Admin and map routes, 2026-12-08 around 15:00 CET, Juha over Tailscale: `admin.pixelpeak.test` and `map.pixelpeak.test` sent an unauthenticated browser to Authentik and, after login, reached the admin app on media01 and the map on game01. See [IAM-01](#iam-01) and [MAP-01](#map-01).
- Status: PASS. All five web hosts route through Traefik to the intended service.

### PRX-02

- Date / tester: 2026-12-04, Arthur.
- Preconditions / identity: Jellyfin is running on media01 with port `8096` published on the lab address. Requests come from edge01 and from a Windows client.
- Action: run `curl --connect-timeout 4 -fsi http://10.20.27.122:8096/health` from edge01. In Windows, run `curl.exe --noproxy "*" --connect-timeout 4 -fsS http://10.20.27.122:8096/health` and repeat with the media01 Tailscale address `100.117.86.0`.
- Expected: edge01 receives HTTP `200`. The Windows client cannot connect directly to either media01 address on port `8096`.
- Actual / evidence: edge01 received `HTTP/1.1 200 OK`. On Windows, the lab address timed out after 4008 ms and the Tailscale address timed out after 4000 ms. Both client requests returned curl error `28`. [Jellyfin backend test log](../process-dossier.md#8-jellyfin-backend)
- Status: PASS.

### PRX-03

- Date / tester: 2026-12-04, Arthur.
- Preconditions / identity: Windows laptop using the NetBird lab route. Authentik, PostgreSQL, Traefik and the join and map backends are running. PostgreSQL uses an internal Docker network with no published port.
- Action: make direct HTTP requests to `10.20.27.122:8081` and `10.20.27.123:8082` with a four-second connection timeout. Use `Test-NetConnection` to probe `10.20.27.121:8080` and `10.20.27.122` on TCP `9000` and `5432`. See [WEB-02](#web-02) and [MAP-03](#map-03).
- Expected: the client cannot connect directly to the PostgreSQL, Authentik, join or map backend ports or the Traefik dashboard port.
- Actual / evidence: the join and map backend requests timed out. The dashboard, Authentik and PostgreSQL port probes each returned `TcpTestSucceeded: False`. The Authentik and PostgreSQL probes showed the NetBird interface `wt0`. [Join page and proxy test log](../process-dossier.md#7-traefik-and-join-page) and [Authentik deployment log](../process-dossier.md#9-authentik-deployment-and-groups)
- Status: PASS.

### WEB-01

- Date / tester: 2026-12-04, Arthur.
- Preconditions / identity: Windows laptop without an application session. The first request used NetBird with Tailscale disconnected. The second used the normal hostname with Tailscale enabled.
- Action: run `curl.exe --noproxy "*" --resolve join.pixelpeak.test:80:10.20.27.121 -fsSI http://join.pixelpeak.test/` on the lab path and `curl.exe --noproxy "*" -fsSI http://join.pixelpeak.test/` with Tailscale enabled.
- Expected: both requests return HTTP `200` without a login redirect.
- Actual / evidence: both requests returned HTTP `200` with `Content-Type: text/html`, `Content-Length: 1790`, `Referrer-Policy: no-referrer` and `X-Content-Type-Options: nosniff`. [Join page and proxy test log](../process-dossier.md#7-traefik-and-join-page)
- Status: PASS.

### WEB-02

- Date / tester: 2026-12-04, Arthur.
- Preconditions / identity: the join service binds the media01 lab address. Traefik on edge01 has a [single upstream](../../edge01/traefik/dynamic/join.yml) at `10.20.27.122:8081`. The laptop used NetBird with Tailscale disconnected for the direct check.
- Action: request the page through Traefik as in [WEB-01](#web-01), then run `curl.exe --noproxy "*" --connect-timeout 4 -I http://10.20.27.122:8081/` from the laptop.
- Expected: edge01 can proxy the join page from media01. A direct client connection to media01 times out.
- Actual / evidence: Traefik returned HTTP `200` through its configured media01 upstream. The direct request timed out after 4009 ms (`curl` exit code 28). [Join page and proxy test log](../process-dossier.md#7-traefik-and-join-page)
- Status: PASS.

### JEL-01

- Date / tester: 2026-12-08 around 12:07 CET, Juha.
- Preconditions / identity: `pp-test-media` (member of `pp-media-users`), Windows laptop over Tailscale, new private window signed out of Jellyfin and Authentik. Authentik application `jellyfin` with one group binding to `pp-media-users`. K0lin SSO-Auth `5.1.1.0` with provider `authentik`, admin roles empty and access to the test library only.
- Action: open `http://jellyfin.pixelpeak.test`, click **Sign in with Authentik**, log in as `pp-test-media`, play `PixelPeak-Test`.
- Expected: Authentik sends the user back to Jellyfin, the plugin provisions a non-admin account and the test file plays.
- Actual: `pp-test-media` landed in Jellyfin and the Dashboard showed it playing `PixelPeak-Test` in Chrome. In the user profile, **Allow this user to manage the server** is unticked.
- Status: PASS.
- Evidence: [login page with **Sign in with Authentik**](<../../screenshots/Screenshot 2026-12-08 115907.png>), [Jellyfin user list](<../../screenshots/Screenshot 2026-12-08 121154.png>), [`pp-test-media` playing `PixelPeak-Test`](<../../screenshots/Screenshot 2026-12-08 120800.png>), [`pp-test-media` permissions, "manage the server" unticked](<../../screenshots/Screenshot 2026-12-08 120857.png>). [Process dossier](../process-dossier.md#11-jellyfin-browser-setup)
- Issue: the first attempt failed with `HTTPS required` from the plugin's OIDC client; fixed by `DisableHttps` on the provider (see the dossier and [R-09](risk-register.md)).

### JEL-02

- Date / tester: 2026-12-08 around 12:09 CET, Juha.
- Preconditions / identity: `pp-test-playtester` (not in `pp-media-users`), new private window, same setup as [JEL-01](#jel-01).
- Action: click **Sign in with Authentik** on the Jellyfin login page and log in as `pp-test-playtester`.
- Expected: Authentik denies access to the `jellyfin` application and Jellyfin creates no account.
- Actual: Authentik showed **Permission denied** for `pp-test-playtester`. Earlier, around 12:04, `akadmin` got the same denial ("Policy binding 'None' returned result 'False'"), so the Authentik admin is not automatically a media user either.
- Status: PASS. Around 12:11 CET the Jellyfin user list showed only `pp-test-media` and `root`, so no account was created for `pp-test-playtester`.
- Evidence: [Authentik binding to `pp-media-users` only](<../../screenshots/Screenshot 2026-12-08 115404.png>), [denial for `pp-test-playtester`](<../../screenshots/Screenshot 2026-12-08 120937.png>), [Jellyfin user list with only `pp-test-media` and `root`](<../../screenshots/Screenshot 2026-12-08 121154.png>).
- Issue:

### IAM-01

- Date / tester: 2026-12-08 around 14:55 CET, Juha, Windows laptop over Tailscale.
- Preconditions / identity: `admin.pixelpeak.test` route with `strip-identity-headers` and `authentik-forward-auth`. Authentik proxy provider `adminapp` (forward auth, single application) with authorization flow `pixelpeak-admin-step-up` and binding `pp-it-admins`. `pp-test-it` (in `pp-it-admins`) has an enrolled TOTP device. `pp-test-map` is not in `pp-it-admins`. Each user in a new private window.
- Action: open `http://admin.pixelpeak.test` and log in as each user.
- Expected: `pp-test-it` gets a TOTP prompt after the password and then the admin page. `pp-test-map` is denied.
- Actual: without a session Traefik sent the browser to Authentik ("Log in to continue to adminapp"). `pp-test-it` was asked for a TOTP code after the password and then saw the admin page with `X-Authentik-Username: pp-test-it`, `X-Authentik-Groups: pp-it-admins`, `X-Authentik-Meta-App: adminapp` and `X-Forwarded-Host: admin.pixelpeak.test`. Around 15:00 CET `pp-test-map` was denied after login.
- Status: PASS.
- Evidence: admin page for `pp-test-it` (screenshot in the project chat, still to add to `screenshots/`).
- Issue:

### IAM-02

- Date / tester: 2026-12-08 around 15:04 CET, Juha, Windows laptop over Tailscale.
- Preconditions / identity: admin and map routes protected as in [IAM-01](#iam-01) and [MAP-01](#map-01). No Authentik session (plain `curl.exe`, no cookies).
- Action: `curl.exe -s -o NUL -w "%{http_code} %{redirect_url}" -H "X-Authentik-Username: pp-test-it" -H "X-Authentik-Groups: pp-it-admins" http://admin.pixelpeak.test/`, and the same for `http://map.pixelpeak.test/` with `pp-test-map` and `pp-map-viewers`.
- Expected: no access to the backend; Authentik redirects to login. The self-supplied headers do not bypass forward auth.
- Actual: both requests returned `302` to `http://auth.pixelpeak.test/application/o/authorize/` with the outpost callback on the requested host as redirect URI. Neither backend was reached.
- Status: PASS.
- Evidence: PowerShell output in the project chat (client ID and state values left out here).
- Issue: none. Defence in depth: `strip-identity-headers` removes client-supplied `X-Authentik-*` headers before forward auth ([forward-auth.yml](../../edge01/traefik/dynamic/forward-auth.yml)), and `DOCKER-USER` lets only edge01 reach the backends ([PRX-03](#prx-03), [MAP-03](#map-03)).

### IAM-03

- Date / tester: 2026-12-04, Arthur.
- Preconditions / identity: Authentik has an invitation enrollment flow for External users. The candidate does not yet have an account. [Enrollment runbook](../operations/installation-runbook.md#10-create-the-authentik-groups-and-enrollment-flow)
- Action: redeem a valid invitation as `pp-test-pending`, then inspect the user type and pending group membership in the admin interface.
- Expected: Authentik creates an active External user and assigns `pp-pending-players` during enrollment.
- Actual / evidence: the Users list showed `pp-test-pending` as active and External. The `pp-pending-players` Users tab showed the account as a member. The post-enrollment page reported that the application dashboard is limited to Internal users. [Invitation enrollment log](../process-dossier.md#10-invitation-enrollment)
- Status: PASS.

### IAM-04

- Date / tester: 2026-12-05, Arthur.
- Preconditions / identity: the deployed enrollment flow is `pixel-peak-enrollment`. Each negative test requires a signed-out browser session. The expired invitation must be unused. The consumed single-use invitation must be tested before its original expiry.
- Action: open the flow with an invalid token, an expired invitation and a consumed single-use invitation.
- Expected: Authentik rejects all three attempts before registration and creates no new account.
- Actual / evidence: the expired invitation (12:34 CET), consumed single-use invitation (12:39 CET) and dummy token (12:40 CET) each reached `pixel-peak-enrollment` in a fresh Incognito session. Authentik displayed “Ongeldige uitnodiging/uitnodiging niet gevonden” for each and stopped before registration. [Invitation enrollment log](../process-dossier.md#10-invitation-enrollment)
- Status: PASS.

### IAM-05

- Date / tester: 2026-12-08 around 12:10 CET, Juha (Jellyfin part only).
- Preconditions / identity: `pp-test-pending` (External user in `pp-pending-players`), new private window, same Jellyfin setup as [JEL-01](#jel-01).
- Action: log in as `pp-test-pending` through **Sign in with Authentik**.
- Expected: no Jellyfin access and no Jellyfin account.
- Actual: Authentik showed **Permission denied** with "Interface can only be accessed by internal users". This message comes from Authentik's user interface for External users, not from the `jellyfin` application binding, so the denial happened at that step.
- Status: PASS for Jellyfin access. The Jellyfin user list showed only `pp-test-media` and `root`, so no account was created for `pp-test-pending`.
- Minecraft part, 2026-12-08 around 13:24 CET, Juha: `whitelist.json` on game01 listed only the two approved playtester profiles and no profile for the pending user. A pending user also gets no tailnet invite, so they are outside `group:minecraft`, and the policy blocks TCP 25565 for such identities ([VPN-03](#vpn-03)). Both the network and the application layer refuse.
- Map and admin part, 2026-12-08 around 15:06 CET, Juha over Tailscale: `pp-test-pending` opened `http://map.pixelpeak.test` and `http://admin.pixelpeak.test` in a new private window and was denied on both after login. The user is in neither `pp-map-viewers` nor `pp-it-admins` ([MAP-02](#map-02), [IAM-01](#iam-01)).
- Status overall: PASS. A pending user gets no Jellyfin, Minecraft, map or admin access.
- Evidence: [denial for `pp-test-pending`](<../../screenshots/Screenshot 2026-12-08 121034.png>), [Jellyfin user list](<../../screenshots/Screenshot 2026-12-08 121154.png>).
- Issue:

### IAM-06

- Date / tester: 2026-12-08 around 15:30–15:55 CET, Juha, Windows laptop over Tailscale.
- Preconditions / identity: `pp-test-pending` (External user, only in `pp-pending-players`). Steps from [enrollment-lifecycle.md](../access/enrollment-lifecycle.md), role **Map viewer**. Each check in a new private window.
- Action: approve: add the user to `pp-map-viewers` and remove it from `pp-pending-players`, then open the map, admin app and Jellyfin. Offboard: deactivate the user in Authentik, remove it from `pp-map-viewers` and end its sessions, then refresh the open map window and try a new login. Finally reactivate the user and put it back in `pp-pending-players` only.
- Expected: after approval only the map works; admin and Jellyfin stay denied. After offboarding the existing session no longer gives access to the map. Tailscale and the whitelist do not change for a map viewer.
- Actual: after approval the map was shown and admin and Jellyfin were still denied. Forward auth works for External users. After the user was deactivated, refreshing the open map window ended on the Authentik login page instead of the map, so the existing session no longer gave access.
- Status: PASS. Resetting the user to `pp-pending-players` only is still to confirm (see TODO §7).
- Evidence:
- Issue: the Tailscale side of approval and offboarding (adding and removing `group:minecraft`) was exercised with Arthur's move and restore in [VPN-04](#vpn-04).

### MAP-01

- Date / tester: 2026-12-08 around 15:00 CET, Juha, Windows laptop over Tailscale.
- Preconditions / identity: `map.pixelpeak.test` route with `strip-identity-headers` and `authentik-forward-auth`. Authentik proxy provider `map` (forward auth, single application) with binding `pp-map-viewers`. `pp-test-map` is in `pp-map-viewers`. New private window.
- Action: open `http://map.pixelpeak.test` and log in as `pp-test-map`.
- Expected: after login the generated map from game01 is shown.
- Actual: the map was shown after login.
- Status: PASS.
- Evidence:
- Issue:

### MAP-02

- Date / tester: 2026-12-08 around 15:00 CET, Juha, Windows laptop over Tailscale.
- Preconditions / identity: same route and provider as [MAP-01](#map-01). `pp-test-media` is not in `pp-map-viewers`. New private window.
- Action: open `http://map.pixelpeak.test` and log in as `pp-test-media`.
- Expected: Authentik denies access and the map is not shown.
- Actual: access was denied after login.
- Status: PASS.
- Evidence:
- Issue:

### MAP-03

- Date / tester: 2026-11-30 and 2026-12-04, Arthur.
- Preconditions / identity: the static map is served on the game01 lab address. The direct checks use edge01 as the allowed source and media01 plus a NetBird-routed laptop as sources outside the allowlist. Tailscale was disconnected for the laptop check.
- Action: run `curl -fsSI http://10.20.27.123:8082/map.png` from edge01, `curl --connect-timeout 3 -I http://10.20.27.123:8082/map.png` from media01 and `curl.exe --noproxy "*" --connect-timeout 4 -I http://10.20.27.123:8082/map.png` from the laptop.
- Expected: edge01 reaches the PNG. The two other sources time out. A spoofed identity header cannot grant access through the protected route.
- Actual / evidence: the request from edge01 succeeded and the request from media01 timed out. The laptop request timed out after 4010 ms (`curl` exit code 28). [World map deployment log](../process-dossier.md#6-static-world-map) and [NetBird test log](../process-dossier.md#7-traefik-and-join-page)
- Status: BLOCKED for the full test. The direct backend checks passed. The spoofed identity-header check requires the protected route through Traefik and Authentik.
- Retest 2026-12-08 around 15:04 CET, Juha over Tailscale: a request to `map.pixelpeak.test` with self-supplied `X-Authentik-Username: pp-test-map` and `X-Authentik-Groups: pp-map-viewers` and no session returned `302` to the Authentik login. See [IAM-02](#iam-02).
- Status: PASS. The backend is reachable only from edge01, and a supplied identity header grants no access.

### FAIL-01

- Date / tester: 2026-12-08 around 15:10 CET, Juha, Windows laptop over Tailscale.
- Preconditions / identity: admin and map routes protected by forward auth ([IAM-01](#iam-01), [MAP-01](#map-01)). The Authentik server on media01 was stopped for the test. Plain `curl.exe` requests without a session.
- Action: `curl.exe -s -o NUL -w "%{http_code}" http://admin.pixelpeak.test/`, the same for `map.pixelpeak.test` and `join.pixelpeak.test`. In a private window, click **Sign in with Authentik** on `jellyfin.pixelpeak.test`.
- Expected: admin and map fail closed (no backend content), a new Jellyfin SSO login fails, the join page stays up.
- Actual: admin `500`, map `500`, join `200`. Traefik's forward auth could not reach the outpost and refused the request instead of passing it to the backend. The join route has no forward auth and kept working. The Jellyfin SSO button loaded for a while and then showed Jellyfin's "Error processing request" page, so no session was created.
- Recovery: after restarting the Authentik server, `curl.exe -s -o NUL -w "%{http_code}" http://auth.pixelpeak.test/-/health/ready/` returned `200`.
- Status: PASS.
- Evidence: PowerShell output in the project chat.
- Issue:

### MC-01

- Date / tester: 2026-11-30, Arthur.
- Preconditions / identity: Minecraft Java 26.3 and a whitelisted Java profile. The tailnet test used a member of `group:minecraft`. The lab-side test used NetBird with Tailscale disconnected.
- Action: join `mc.pixelpeak.test` over Tailscale and `10.20.27.123:25565` via NetBird's lab route.
- Expected: the approved profile joins the world on both paths.
- Actual / evidence: both joins succeeded. After placing a block, disconnecting and restarting the Minecraft container, the player rejoined and confirmed the block was still present.
- Status: PASS.

### MC-02

- Date / tester: 2026-11-30, Arthur.
- Preconditions / identity: tailnet user outside `group:minecraft`, a lab-side client with access to `game01`, and an unlisted Java profile used from a client that can reach the game port.
- Action: test TCP/25565 over Tailscale as the non-member, test TCP/25575 on `10.20.27.123` from the lab side, and attempt a join using the unlisted Java profile.
- Expected: both TCP probes fail and Minecraft rejects the unlisted profile.
- Actual / evidence: the non-member failed the game-port probe in [VPN-03](#vpn-03), the lab-side RCON port test failed with `TcpTestSucceeded=False`, and Minecraft rejected the unlisted profile.
- Status: PASS.
