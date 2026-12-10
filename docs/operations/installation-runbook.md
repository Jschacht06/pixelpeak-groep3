# Installation runbook

This runbook covers the VM layout and Docker installation. Add the service deployment steps as they are tested.

## 1. Prepare Proxmox

See the [IP plan](../network/ip-plan.md), the [bridge setup](../../proxmox/network-plan.md), and the [resource budget](../architecture/resource-budget.md).

## 2. Create the VMs

Use the VM IDs, resources, network settings and Debian release in the [VM inventory](../../proxmox/vm-inventory.md). Record the VM creation commands and address checks when they are available. Set up SSH and apply the [host firewall rules](host-firewall.md).

## 3. Install Docker and Compose

On each fresh Debian VM, use Docker's convenience installer. It configures Docker's apt repository and installs Docker Engine and the Compose plugin. [Docker quick install](https://docs.docker.com/get-docker/engine/)

```bash
curl -fsSL https://get.docker.com | sudo sh
```

Record the versions, smoke test and post-install listeners on each VM. Chapter 11 specifies Compose v2. Current packages may report Compose v5, which uses the same CLI. [Docker Compose FAQ](https://docs.docker.com/compose/support-and-feedback/faq/)

```bash
sudo docker version
docker compose version
sudo docker run --rm hello-world
sudo ss -tulpn
```

Compare the listeners with the [pre-Docker inventory](listeners/before-docker.md). On `media01` and `game01`, verify the [container firewall rules](host-firewall.md#verify-after-installing-docker) before publishing backend ports.

## 4. Set up CoreDNS and Tailscale split DNS

On `edge01`, check that the lab and Tailscale addresses from the [IP plan](../network/ip-plan.md) are present and that TCP and UDP port 53 are available on those addresses. The [Corefile](../../edge01/dns/Corefile) binds each address and serves `pixelpeak.test` with records for that network. CoreDNS uses host networking so it can bind those interfaces directly and use the existing UFW DNS rules. [CoreDNS bind](https://coredns.io/plugins/bind/)

```bash
cd /opt/pixelpeak-groep3/edge01
sudo docker compose up -d coredns
sudo docker compose ps
sudo ss -tulpn 'sport = :53'
```

From a Tailscale-connected Windows client, query CoreDNS directly before changing the tailnet DNS settings. Repeat from a lab client against `10.20.27.121` where available.

```powershell
Resolve-DnsName -Name jellyfin.pixelpeak.test -Type A -Server 100.95.92.24 -DnsOnly
Resolve-DnsName -Name mc.pixelpeak.test -Type A -Server 100.95.92.24 -DnsOnly
```

In the Tailscale admin console under **DNS**, add `100.95.92.24` as a custom nameserver and enable **Restrict to domain** for `pixelpeak.test`. Confirm the Windows client uses Tailscale DNS settings. Test without `-Server` so Windows uses the split DNS policy. [Tailscale DNS](https://tailscale.com/docs/reference/dns-in-tailscale)

```powershell
'jellyfin', 'map', 'mc' | ForEach-Object { Resolve-DnsName -Name "${_}.pixelpeak.test" -Type A -DnsOnly -NoHostsFile }
```

Jellyfin, Authentik, admin, join and map resolve to `edge01`. Minecraft resolves to `game01`. On Tailscale those answers should be `100.95.92.24` and `100.74.79.75`, respectively. Queries to the lab DNS listener return `10.20.27.121` and `10.20.27.123`. Save the split DNS results for [DNS-01](../testing/acceptance-tests.md#dns-01).

## 5. Deploy Minecraft on game01

The [Compose file](../../game01/compose.yml) pins vanilla Minecraft Java Edition 26.3 and the itzg Java 25 image. Docker publishes TCP/25565 on the lab and Tailscale addresses of `game01`. The world is stored in a named volume at `/data`. The image provides the health check. [Minecraft Java Edition 26.3](https://feedback.minecraft.net/hc/en-us/articles/48913133328013-Minecraft-Java-Edition-26-3)

Pull the config on `game01` and open the local `.env`.

```bash
cd /opt/pixelpeak-groep3 && git pull --ff-only && cd game01 && nano .env
```

Set `MINECRAFT_EULA=true` after accepting the Minecraft EULA. [Minecraft EULA](https://www.minecraft.net/en-us/eula)

```dotenv
MINECRAFT_EULA=true
```

Run `sudo docker compose up -d --wait` from `game01`. Confirm the container is healthy and the two port bindings are present with `sudo docker compose ps`. If startup fails, check `sudo docker compose logs --tail 60 minecraft`.

### Manage the Minecraft whitelist

Minecraft stores its whitelist in `/data/whitelist.json` in the same persistent volume as the world. Use the local console pipe through SSH on `game01` to update it while the server is running. RCON stays disabled. [itzg console commands](https://docker-minecraft-server.readthedocs.io/en/latest/sending-commands/commands/#when-rcon-is-disabled)

Replace `ExampleJavaName` with the player's Minecraft Java profile name. Run `add` for approval and `remove` for offboarding. `list` writes the current players to the server log, which can be checked with `sudo docker compose logs --tail 20 minecraft`.

```bash
sudo docker compose exec -T --user 1000 minecraft mc-send-to-console whitelist add ExampleJavaName
sudo docker compose exec -T --user 1000 minecraft mc-send-to-console whitelist list
sudo docker compose exec -T --user 1000 minecraft mc-send-to-console whitelist remove ExampleJavaName
```

Chapter 11 §6.6 treats approval and offboarding as three separate steps. Update `pp-playtesters` in Authentik, `group:minecraft` in Tailscale, and the Minecraft whitelist on `game01`. The Java profile name and Tailscale identity are recorded for the approved player in their respective systems.

### Verify access and persistence

Coordinate with the tailnet admin to add an approved tester's Tailscale identity to the existing `group:minecraft`. The Minecraft whitelist uses the Java profile name, while the tailnet group uses the Tailscale identity.

| Test | Client and action | Expected result |
|---|---|---|
| `VPN-02`, `MC-01` | As a whitelisted tailnet playtester, run `Test-NetConnection mc.pixelpeak.test -Port 25565` in PowerShell and connect to that name in Minecraft Java 26.3. | The name resolves to `100.74.79.75`, TCP succeeds, and the player joins. |
| `MC-01` | From a lab-side client, connect to `10.20.27.123:25565` using the approved Minecraft Java profile. | The player joins via the lab address. |
| `VPN-03`, `MC-02` | As a media-only tailnet user outside `group:minecraft`, run `Test-NetConnection 100.74.79.75 -Port 25565`. | `TcpTestSucceeded` is `False`. |
| Whitelist | Try joining from a reachable client with a second Java profile outside the whitelist. | Minecraft rejects the login. |
| `MC-02` | From the lab, run `Test-NetConnection 10.20.27.123 -Port 25575`. Check the server property with `sudo docker compose exec minecraft grep '^enable-rcon=' /data/server.properties`. | TCP fails and the property is `enable-rcon=false`. |
| Persistence | Place a block in the world, disconnect, run `sudo docker compose restart minecraft`, then rejoin once healthy. | The block and world are still there. |

Record the results and the tester roles in the [acceptance matrix](../testing/acceptance-tests.md).

## 6. Generate and serve the world map

This is the one-time static export allowed by Chapter 11 §6.10. `map-render` runs manually and reads the Minecraft volume without write access. mcmap 3.0.4 supports the Java 26.3 world format. It renders a radius of 128 blocks at up to one vCPU and 1 GiB of RAM. Only the PNG and the web page are served by the web container. [mcmap release](https://github.com/spoutn1k/mcmap/releases/tag/v3.0.4)

In Minecraft, press F3 in an explored area and note the block X and Z coordinates. On `game01`, pull the deployment config and work from the `game01` directory. Stop Minecraft during the export so the world is flushed to disk and the render can use its memory budget.

```bash
cd /opt/pixelpeak-groep3 && git pull --ff-only && cd game01
sudo docker compose stop minecraft
```

Replace `120 -80` with the X and Z values you noted. The first run also builds the renderer.

```bash
sudo docker compose run --rm --build map-render 120 -80
```

Start Minecraft again after the render completes or fails.

```bash
sudo docker compose up -d --wait minecraft
```

The renderer reports the coordinates and PNG size. The output is `world-map/output/map.png` and is ignored by Git. Before starting the web container, check `sudo iptables -S DOCKER-USER` on `game01` for the lab-interface drop and the edge01 exception from the [host firewall rules](host-firewall.md#verify-after-installing-docker).

```bash
sudo docker compose up -d --wait world-map
sudo docker compose ps
```

From `edge01`, run `curl -fsSI http://10.20.27.123:8082/map.png`. Expect HTTP `200` and `Content-Type: image/png`. From `media01`, run `curl --connect-timeout 3 -I http://10.20.27.123:8082/map.png`. Expect a timeout. The map is served only on the lab address of `game01`, with edge01 allowed by both the firewall and Nginx. Record the backend reachability evidence for [MAP-03](../testing/acceptance-tests.md#map-03).

Add the `map.pixelpeak.test` Traefik route once Authentik forward auth is ready for `pp-map-viewers` (added on 2026-12-08, see [§12](#12-protect-the-admin-app-and-map-with-forward-auth)). Use that route to test group access, header spoofing and fail-closed behavior. [MAP-01](../testing/acceptance-tests.md#map-01) and [MAP-02](../testing/acceptance-tests.md#map-02)

## 7. Deploy Traefik and the public join page

This adapts the Chapter 8 Compose and file-provider pattern to the two PixelPeak VMs. The [static Traefik config](../../edge01/traefik/traefik.yml) sets the entrypoints and JSON access logs. The [join router](../../edge01/traefik/dynamic/join.yml) serves the same host name on the lab and Tailscale entrypoints over HTTP. Access logs keep the host, router, entrypoint and status fields. The dashboard API is disabled. [Traefik file provider](https://doc.traefik.io/traefik/v3.7/reference/routing-configuration/dynamic-configuration-methods/)

SSH to `media01` over Tailscale. Before publishing the join backend confirm that `DOCKER-USER` still contains the edge01 source exception and the `ens18` drop rule.

```bash
cd /opt/pixelpeak-groep3 && git pull --ff-only && cd media01
sudo iptables -S DOCKER-USER
sudo docker compose up -d --wait join-page
```

SSH to `edge01` and start Traefik.

```bash
cd /opt/pixelpeak-groep3 && git pull --ff-only && cd edge01
sudo docker compose up -d --wait traefik
curl -fsSI http://10.20.27.122:8081/
```

The join page is publicly reachable from the group lab subnet `10.20.0.0/16` and devices allowed to connect to edge01 over Tailscale. Use the NetBird-routed laptop as a lab-side test client with Tailscale disconnected. The curl override preserves the web host name while targeting the lab IP.

```powershell
curl.exe --noproxy "*" --resolve join.pixelpeak.test:80:10.20.27.121 -fsSI http://join.pixelpeak.test/
curl.exe --noproxy "*" --connect-timeout 4 -I http://10.20.27.122:8081/
Test-NetConnection 10.20.27.121 -Port 8080
```

Expect HTTP `200` with no login for the first request, a timeout for the direct backend request, and `TcpTestSucceeded: False` for the dashboard port. Use the browser to check the invitation instructions and conduct rules.

Repeat the proxy request over Tailscale with the normal split DNS lookup. Expect HTTP `200` without a login. From edge01, check `sudo docker compose logs --tail 20 traefik` for the `join@file` router on both entrypoints and the backend status. Record [WEB-01](../testing/acceptance-tests.md#web-01) and [WEB-02](../testing/acceptance-tests.md#web-02), and the dashboard portion of [PRX-03](../testing/acceptance-tests.md#prx-03).

```powershell
curl.exe --noproxy "*" -fsSI http://join.pixelpeak.test/
```

## 8. Deploy the Jellyfin backend

The [media01 Compose file](../../media01/compose.yml) uses Jellyfin 12.4, limited to one vCPU and 1.5 GiB RAM. It uses the image's built-in health check, named volumes for configuration and cache, and a read-only `/media` mount. Port `8096` binds to the media01 lab IP. The existing [Docker firewall rules](host-firewall.md) allow connections from edge01 on the lab network. [Jellyfin container documentation](https://jellyfin.org/docs/general/installation/container/)

SSH to `media01` over Tailscale. Check that the edge01 source exception and `ens18` drop are in the live firewall before starting the service.

```bash
cd /opt/pixelpeak-groep3 && git pull --ff-only && cd media01 && sudo iptables -S DOCKER-USER
```

Once the firewall rules are in place, start Jellyfin.

```bash
mkdir -p media && sudo docker compose up -d --wait jellyfin && sudo docker compose ps jellyfin
```

Generate a 10-second test pattern with an audio tone using the FFmpeg shipped with Jellyfin. You can also use your own short browser-compatible MP4. Store one or two lawful clips up to 1 GB total in `media01/media/`, which Git ignores. The library path inside Jellyfin is `/media`.

```bash
sudo docker compose exec -T jellyfin /usr/lib/jellyfin-ffmpeg/ffmpeg -v error -y \
  -f lavfi -i testsrc2=size=640x360:rate=24 -f lavfi -i sine=frequency=440:sample_rate=48000 \
  -t 10 -c:v libx264 -pix_fmt yuv420p -c:a aac -movflags +faststart /tmp/pixelpeak-test.mp4 && \
sudo docker compose cp jellyfin:/tmp/pixelpeak-test.mp4 ./media/PixelPeak-Test.mp4
```

From `edge01`, expect HTTP `200`. [Jellyfin health endpoint](https://jellyfin.org/docs/general/networking/monitoring/)

```bash
curl --connect-timeout 4 -fsi http://10.20.27.122:8096/health
```

From the Windows laptop using NetBird with Tailscale disconnected, expect a timeout. Then connect to Tailscale and probe the media01 Tailscale IP. That connection should also fail. Record both client results and the edge01 result for [PRX-02](../testing/acceptance-tests.md#prx-02).

```powershell
# NetBird lab route, Tailscale disconnected
curl.exe --noproxy "*" --connect-timeout 4 -fsS http://10.20.27.122:8096/health

# Tailscale connected
curl.exe --noproxy "*" --connect-timeout 4 -fsS http://100.117.86.0:8096/health
```

Continue with [Jellyfin browser setup and Authentik integration](#11-configure-jellyfin-for-authentik).

## 9. Deploy Authentik

The [Authentik Compose project](../../media01/authentik/compose.yml) adapts the Chapter 9 server, worker and PostgreSQL setup. Authentik uses the embedded outpost for the later forward-auth routes. PostgreSQL is attached to an internal network shared by the server and worker, with no published port. The Authentik backend binds to `10.20.27.122:9000` and uses the same edge01 exception in `DOCKER-USER` as Jellyfin. [Authentik architecture](https://docs.goauthentik.io/core/architecture/) and [embedded outpost](https://docs.goauthentik.io/add-secure-apps/outposts/embedded/)

Complete the first-run wizard through SSH before pulling the Authentik route on edge01. Start on `media01` and verify the edge01 exception appears before the `ens18` drop in the live firewall.

```bash
cd /opt/pixelpeak-groep3 && git pull --ff-only && cd media01/authentik && sudo iptables -S DOCKER-USER
```

Create the Git-ignored `.env` on the first install. Reuse it on subsequent starts so the Authentik secret and PostgreSQL password stay stable.

```bash
if [ ! -e .env ]; then
  (
    umask 077
    set -o noclobber
    pg_pass=$(openssl rand -hex 24) && secret_key=$(openssl rand -hex 48) &&
      printf 'PG_PASS=%s\nAUTHENTIK_SECRET_KEY=%s\n' "$pg_pass" "$secret_key" > .env
  )
fi
sudo docker compose up -d --wait --wait-timeout 600 && sudo docker compose ps
```

The first pull and database migrations can take several minutes. The server and worker use the image health check with an eight-minute startup grace period. If Compose reports an unhealthy container during initialization, check status and the latest migration output before restarting any service.

```bash
sudo docker compose ps
sudo docker compose logs --tail 15 server worker
```

If migrations are still advancing, let them finish and check again. Continue to the setup wizard when both Authentik services are healthy. [Authentik monitoring](https://docs.goauthentik.io/sys-mgmt/ops/monitoring)

On the Windows laptop with Tailscale connected, open a local SSH tunnel through edge01. Add the same key option you normally use for SSH if needed.

```powershell
ssh -N -o ExitOnForwardFailure=yes -L 127.0.0.1:19000:10.20.27.122:9000 arthur@100.95.92.24
```

Visit `http://127.0.0.1:19000/if/flow/initial-setup/` including the trailing slash. Set a unique lab password for `akadmin` and use `http://auth.pixelpeak.test` if asked for the base URL. Close the tunnel with Ctrl+C after completing the wizard. [Authentik first steps](https://docs.goauthentik.io/install-config/first-steps/) and [Base URL setting](https://docs.goauthentik.io/sys-mgmt/settings/)

On `edge01`, pull the Traefik file after setup is complete. Its file provider watches the dynamic directory. Confirm an HTTP `200` from both the backend and the lab entrypoint.

```bash
cd /opt/pixelpeak-groep3 && git pull --ff-only
curl --connect-timeout 4 -fsi http://10.20.27.122:9000/-/health/ready/
curl --connect-timeout 4 -fsi --resolve auth.pixelpeak.test:80:10.20.27.121 http://auth.pixelpeak.test/-/health/ready/
```

On the Windows laptop with Tailscale enabled, browse to `http://auth.pixelpeak.test/if/admin/` and sign in. Verify the readiness URL returns HTTP `200` and reports the edge01 Tailscale address `100.95.92.24` as its peer.

```powershell
curl.exe --noproxy "*" -fsi -w "Peer: %{remote_ip}\n" http://auth.pixelpeak.test/-/health/ready/
```

With NetBird connected and Tailscale disconnected, confirm the lab route reaches Traefik while direct backend ports stay closed. Expect HTTP `200` and `TcpTestSucceeded: False` for both port probes. Record the PostgreSQL result for [PRX-03](../testing/acceptance-tests.md#prx-03).

```powershell
curl.exe --noproxy "*" --resolve auth.pixelpeak.test:80:10.20.27.121 -fsi http://auth.pixelpeak.test/-/health/ready/
Test-NetConnection 10.20.27.122 -Port 9000
Test-NetConnection 10.20.27.122 -Port 5432
```

If the Authentik dashboard reports a clock difference, check `timedatectl status` on media01 and use **Sync now** in Windows **Settings > Time & language > Date & time**. Verify the clocks are synchronized before testing TOTP. [Windows time settings](https://support.microsoft.com/en-us/windows/experience/personalization/set-time-date-and-time-zone-settings-in-windows) and [Authentik TOTP](https://docs.goauthentik.io/add-secure-apps/flows-stages/stages/authenticator_totp/)

## 10. Create the Authentik groups and enrollment flow

Under **Directory > Groups**, create the five groups below with default permissions. Use `akadmin` to set up the lab. Under **Directory > Users**, create the four role test accounts and assign exactly the group shown. Use **Reset password** to set a unique lab-only password for each account. The pending user comes from the invitation test. [Manage groups](https://docs.goauthentik.io/users-sources/groups/manage_groups/) and [Manage users](https://docs.goauthentik.io/users-sources/user/user_basic_operations/)

| Test user | Account type | Group | Creation |
|---|---|---|---|
| `pp-test-pending` | External | `pp-pending-players` | Invitation flow |
| `pp-test-playtester` | External | `pp-playtesters` | Create in the directory |
| `pp-test-map` | Internal | `pp-map-viewers` | Create in the directory |
| `pp-test-media` | Internal | `pp-media-users` | Create in the directory |
| `pp-test-it` | Internal | `pp-it-admins` | Create in the directory |

The playtester and pending accounts represent external participants. The map, media and IT accounts represent staff for these tests. Test external users through the individual application URL. They do not have an Authentik application dashboard. [External users](https://docs.goauthentik.io/users-sources/user/account-types/external-users/)

1. In **Directory > Invitations**, choose the option to create an enrollment flow with an invitation stage. This option is in the **Flow** list or the arrow beside **New Invitation**, depending on the interface. Use `PixelPeak enrollment` as the display name, `pixel-peak-enrollment` as the slug, and `pixelpeak-invitation` as the invitation stage name. Select **External** and leave **Continue flow without invitation** disabled.
2. Under **Flows and Stages > Flows**, open `pixel-peak-enrollment`. Verify it requires an unauthenticated user. In **Stage Bindings**, identify its **User Write** stage. Edit that stage under **Flows and Stages > Stages** and set **Create users group** to `pp-pending-players`. Save this setting before using the invitation link.
3. Use a single-use invitation for `pixel-peak-enrollment` with a short expiry, such as one hour. Reuse the invitation if the flow wizard already created it. Copy the URL and open it in a private browser window to enroll `pp-test-pending`. In the admin window, verify the user exists as **External** and its only PixelPeak group is `pp-pending-players`. Use the directory to verify enrollment if the external user is denied access to the application dashboard after signup. Keep invitation URLs out of Git, logs and screenshots.
4. On `/if/flow/pixel-peak-enrollment/`, try a dummy `itoken`, an unused invitation after expiry, and a consumed single-use invitation before its original expiry. Close every Incognito window between cases, including the window used to redeem the single-use invitation. If Authentik shows an account name and says the flow does not apply to the current user, repeat the check signed out. A valid rejection stops before registration and creates no account. Record the results for [IAM-03](../testing/acceptance-tests.md#iam-03) and [IAM-04](../testing/acceptance-tests.md#iam-04). Verify service denials for [IAM-05](../testing/acceptance-tests.md#iam-05) after the protected routes are configured. [Authentik invitations](https://docs.goauthentik.io/users-sources/user/invitations/)

## 11. Configure Jellyfin for Authentik

### Verify the IdP connection

Jellyfin resolves `auth.pixelpeak.test` to the lab IP of edge01 inside its container. This gives it a server-to-server path to Authentik discovery and token endpoints using the same issuer hostname as the browser. The backend port remains subject to [PRX-02](../testing/acceptance-tests.md#prx-02). [Docker Compose hostname mappings](https://docs.docker.com/compose/how-tos/networking/#custom-dns-with-extra_hosts)

On `media01`, pull the Compose update and start the Jellyfin service. Check the media mount and expect `HTTP 200` from Authentik through Traefik.

```bash
cd /opt/pixelpeak-groep3 && git pull --ff-only && cd media01
sudo docker compose up -d --wait jellyfin
sudo docker compose exec -T jellyfin ls -lh /media
sudo docker compose exec -T jellyfin curl --noproxy '*' -fsS -o /dev/null -w 'HTTP %{http_code}\n' http://auth.pixelpeak.test/-/health/ready/
```

### Set up the library and local administrator

On Windows with Tailscale connected, open an SSH tunnel through edge01 and keep that terminal open. Add your usual SSH key option if required.

```powershell
ssh -N -o ExitOnForwardFailure=yes -L 127.0.0.1:18096:10.20.27.122:8096 arthur@100.95.92.24
```

1. Open `http://127.0.0.1:18096/`. If the wizard opens, create a local administrator with a unique lab password and store it outside Git. Keep this account available for break-glass access through the tunnel during an IdP outage. [Jellyfin setup wizard](https://jellyfin.org/docs/general/post-install/setup-wizard/)
2. Add a home videos library named `PixelPeak Test` pointing to `/media`. Choose a short browser-compatible clip, such as `PixelPeak-Test.mp4` from section 8. Play it in the browser and check that the dashboard reports **Direct Play**. [Jellyfin libraries](https://jellyfin.org/docs/general/server/libraries/)
3. Go to **Dashboard > Networking > Server Address Settings** and set **Known Proxies** to `10.20.27.121`. In Dutch, the labels are **Netwerken > Instellingen serveradres > Bekende proxy's**. Leave **Published Server URI** blank for this configuration. After **Save**, check for the confirmation at the top or reload and confirm that **Known Proxies** retains the value. Allow client connections from the lab and tailnet through Traefik. If the wizard offers automatic port mapping, leave it off. [Jellyfin reverse proxy documentation](https://jellyfin.org/docs/general/post-install/networking/reverse-proxy/)

To check the persisted value, run the following command on `media01` from `/opt/pixelpeak-groep3/media01`. The `<KnownProxies>` block should contain `<string>10.20.27.121</string>`.

```bash
sudo docker compose exec -T jellyfin grep -A 3 '<KnownProxies' /config/config/network.xml
```

Once the saved entry is confirmed, restart Jellyfin so it applies the proxy setting. [Jellyfin known proxy restart](https://jellyfin.org/docs/general/post-install/networking/advanced/fail2ban/)

```bash
sudo docker compose restart jellyfin
```

### Configure OIDC and activate the route

Chapter 11 §6.8 requires a lecturer-approved Jellyfin SSO/OIDC plugin release. Confirm the repository and version, compatibility with Jellyfin 12.4, and support for the lab's issuer URL before installing it. We use the K0lin fork of SSO Authentication, version `5.1.1.0`: add the repository `https://raw.githubusercontent.com/k0lin/jellyfin-plugin-sso/manifest-release/manifest.json` under **Dashboard > Plugins > Repositories**, install it from the catalog, restart Jellyfin and check that the plugin shows **Active**. [K0lin jellyfin-plugin-sso](https://github.com/K0lin/jellyfin-plugin-sso) Use the plugin's documented client type, scopes and exact callback URI on `jellyfin.pixelpeak.test`. Keep any client secret out of Git and screenshots.

Create the `Jellyfin` application in Authentik with slug `jellyfin` and bind `pp-media-users` as the group allowed to sign in. Use the authorization code flow and a strict redirect URI. Verify that the plugin provisions a non-admin Jellyfin account with access to the test library.

For audit evidence, open the `jellyfin` application's **Policy / Group / User Bindings** tab. Keep the `pp-media-users` binding at order 0 **Enabled** and **Enforced**. Add a second **Enabled** group binding for `pp-media-users` at order 1 with **Dry-run** on. Use **View dry-run results** on the second binding to find the `policy_execution` event after an SSO attempt. The dry-run binding records membership results. Access follows the enforced binding. [Authentik dry-run bindings](https://docs.goauthentik.io/customize/policies/bindings/#dry-run) and [audit evidence](../testing/acceptance-tests.md#authentik-audit-evidence)

In the plugin, add one provider named `authentik` (lowercase, it must match the end of the redirect URI `http://jellyfin.pixelpeak.test/sso/OID/redirect/authentik`) with endpoint `http://auth.pixelpeak.test/application/o/jellyfin/`, the client ID and secret, empty admin roles and only the test library. Because the lab uses plain HTTP, tick the HTTPS option on that provider and save it there. Otherwise the log shows `HTTPS required`. Check that exactly one provider block is stored and that it has `DisableHttps` set to `true` (see [R-09](../testing/risk-register.md)):

```bash
sudo docker compose exec -T jellyfin grep -n -iE "DisableHttps|OidEndpoint" /config/plugins/configurations/SSO-Auth.xml
```

Under **Dashboard > General**, put this in **Login disclaimer** and add `.disclaimerContainer { display: block; }` to **Custom CSS code**:

```html
<form action="http://jellyfin.pixelpeak.test/sso/OID/start/authentik"><button class="raised block emby-button button-submit">Sign in with Authentik</button></form>
```

[Authentik OAuth 2.0 provider](https://docs.goauthentik.io/add-secure-apps/providers/oauth2/) and [application bindings](https://docs.goauthentik.io/add-secure-apps/applications/manage_apps/)

The [Jellyfin route file](../../edge01/traefik/dynamic/jellyfin.yml) lives in Traefik's watched `dynamic/` directory. The planned order was to keep it outside `dynamic/` until Jellyfin setup and the group-restricted OIDC configuration were ready. On 2026-12-08 the route was activated before OIDC so the proxy tests could run first. Until OIDC works, only the local break-glass administrator can log in, so create no other local users. For a rebuild, follow the planned order: move the file into `edge01/traefik/dynamic/` in Git and deploy it to edge01 after OIDC is configured. Then verify `jellyfin.pixelpeak.test` from lab and Tailscale clients. Check WebSocket connectivity and Direct Play through the proxy. Use `pp-test-media` for [JEL-01](../testing/acceptance-tests.md#jel-01), `pp-test-playtester` for [JEL-02](../testing/acceptance-tests.md#jel-02), and `pp-test-pending` for the Jellyfin portion of [IAM-05](../testing/acceptance-tests.md#iam-05). Start each sign-in test signed out of both Jellyfin and Authentik.

## 12. Protect the admin app and map with forward auth

The admin app and the world map have no login of their own. Traefik asks the Authentik embedded outpost on `media01` before every request. The [forward-auth file](../../edge01/traefik/dynamic/forward-auth.yml) defines the middlewares, and the [admin](../../edge01/traefik/dynamic/admin.yml) and [map](../../edge01/traefik/dynamic/map.yml) route files use them. [Authentik forward auth with Traefik](https://docs.goauthentik.io/add-secure-apps/providers/proxy/server_traefik/)

### Start the admin app

The [admin app](../../media01/adminapp/app.py) shows the identity headers it receives. It runs from [media01/compose.yml](../../media01/compose.yml) as an unprivileged, read-only container on `10.20.27.122:8080`. `DOCKER-USER` lets only edge01 reach it.

```bash
cd /opt/pixelpeak-groep3/media01
sudo docker compose up -d --wait adminapp
```

From `edge01`, run `curl -fsS http://10.20.27.122:8080/healthz` and expect `ok`.

### Import the TOTP step-up flow

The [step-up blueprint](../../media01/authentik/blueprints/pixelpeak-admin-step-up.yaml) is based on the Chapter 10 course blueprint. It creates the authorization flow `pixelpeak-admin-step-up`, which asks for a TOTP code on every authorization (`last_auth_threshold: seconds=0`) and denies users without a TOTP device. The [Authentik Compose file](../../media01/authentik/compose.yml) mounts `media01/authentik/blueprints` read-only at `/blueprints/custom` in the server and worker. After changing the mount, recreate the containers with `sudo docker compose up -d` in `media01/authentik` and check:

```bash
sudo docker exec pixelpeak-authentik-worker-1 ls /blueprints/custom
```

Check that **Customization > Blueprints** shows the blueprint as successful and that **Flows and Stages > Flows** lists `pixelpeak-admin-step-up`. If the worker does not pick it up, import the file under **Flows > Import**. [Authentik blueprints](https://docs.goauthentik.io/customize/blueprints/)

### Create the proxy providers

Create both with **Applications > Create with provider**, provider type **Proxy Provider**, mode **Forward auth (single application)**:

| Application | External host | Authorization flow | Binding |
|---|---|---|---|
| `adminapp` | `http://admin.pixelpeak.test` | `pixelpeak-admin-step-up` | `pp-it-admins` |
| `map` | `http://map.pixelpeak.test` | `default-provider-authorization-implicit-consent` | `pp-map-viewers` |

Both use the default authentication flow. After the wizard, open the provider and check the authorization flow, because the review page does not show it. Check that each application has exactly one group binding.

Under **Applications > Outposts**, edit the **authentik Embedded Outpost** and move both applications to **Selected Applications**. Keep `authentik_host: http://auth.pixelpeak.test` in its configuration. Without the outpost assignment, forward auth fails for these hosts.

`pp-test-it` must enroll a TOTP device before testing: sign in at `http://auth.pixelpeak.test` and use **Settings > MFA Devices > Enroll > TOTP Device**. Keep QR codes, seeds and recovery codes out of Git and screenshots. Check the clocks first (see [§9](#9-deploy-authentik)).

### Activate the routes

The route files live in `edge01/traefik/dynamic/`, so `git pull` on edge01 activates them without a restart. Move `forward-auth.yml`, `admin.yml` and `map.yml` together: the routes refer to the middlewares and the `authentik-outpost` service in `forward-auth.yml`, and to `browser-headers` in [join.yml](../../edge01/traefik/dynamic/join.yml).

Each protected router runs `strip-identity-headers` before `authentik-forward-auth`. The strip middleware removes any `X-Authentik-*` header a client sends itself. Forward auth only overwrites the headers the outpost returns, so without the strip step a spoofed header could reach the backend. [IAM-02](../testing/acceptance-tests.md#iam-02) A second router per host sends `/outpost.goauthentik.io/` to the outpost without forward auth, so the login callback can complete.

Test [IAM-01](../testing/acceptance-tests.md#iam-01) with `pp-test-it`, [MAP-01](../testing/acceptance-tests.md#map-01) and [MAP-02](../testing/acceptance-tests.md#map-02) with `pp-test-map` and another test user, then [IAM-02](../testing/acceptance-tests.md#iam-02) and [FAIL-01](../testing/acceptance-tests.md#fail-01). Start each test signed out of Authentik.
