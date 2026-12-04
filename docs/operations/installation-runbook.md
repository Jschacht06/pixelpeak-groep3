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

Add the `map.pixelpeak.test` Traefik route once Authentik forward auth is ready for `pp-map-viewers`. Use that route to test group access, header spoofing and fail-closed behavior. [MAP-01](../testing/acceptance-tests.md#map-01) and [MAP-02](../testing/acceptance-tests.md#map-02)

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

Complete the setup wizard and configure `/media` and the teacher-approved SSO plugin during the Authentik integration, before making `jellyfin.pixelpeak.test` available to users through Traefik. At that stage, configure `10.20.27.121` under Jellyfin's **Known Proxies** and test browser playback for **Direct Play**. [Jellyfin reverse proxy documentation](https://jellyfin.org/docs/general/post-install/networking/reverse-proxy/)
