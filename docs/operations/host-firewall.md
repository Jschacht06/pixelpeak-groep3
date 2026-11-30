# Host firewall (ufw)

Every VM uses **ufw** with default deny for incoming traffic (deny by omission, course Ch3). Because Docker-published ports skip ufw's normal rules, media01 and game01 get one extra block in `/etc/ufw/after.rules` that filters container traffic in Docker's `DOCKER-USER` chain (idea from course Ch10: "the firewall only lets the proxy through to the backend").

## edge01

```bash
sudo apt install -y ufw
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow from 10.20.0.0/16 to any port 22 proto tcp   # SSH from the lab (incl. NetBird path)
sudo ufw allow in on tailscale0 to any port 22 proto tcp    # SSH over Tailscale (policy: IT admins only)
sudo ufw allow 80,443/tcp                                   # Traefik
sudo ufw allow 53                                           # DNS (tcp + udp)
sudo ufw allow 41641/udp                                    # Tailscale direct connections
sudo ufw enable
sudo ufw status verbose
```

`edge01` is the intended entry point for Traefik and DNS. Publish only the intended web and DNS ports and keep the Traefik dashboard private. Docker-published ports should be verified separately from UFW's host-input rules.

## media01 and game01

```bash
sudo apt install -y ufw
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow from 10.20.0.0/16 to any port 22 proto tcp
sudo ufw allow in on tailscale0 to any port 22 proto tcp
sudo ufw allow 41641/udp
cat /opt/pixelpeak-groep3/$(hostname)/host/ufw-docker.rules | sudo tee -a /etc/ufw/after.rules
sudo ufw enable
sudo ufw reload
sudo ufw status verbose
```

The block (`<host>/host/ufw-docker.rules`) lets new IPv4 connections from edge01 (10.20.27.121) on `ens18` reach the normal Docker rules. It drops other new `ens18` traffic, except Minecraft TCP/25565 on game01. Tailnet access is governed by the [Tailscale policy](../access/tailscale-policy.md).

### Verify after installing Docker

On `media01` and `game01`, check the saved block and reload it before publishing backend ports.

```bash
sudo grep -n 'DOCKER-USER' /etc/ufw/after.rules
sudo ufw reload && sudo iptables -S DOCKER-USER
```

Append the host-specific block from the setup step only if it is missing from `/etc/ufw/after.rules`. The loaded chain should show the edge01 source exception and the `ens18` drop on both hosts, with the TCP/25565 exception above the drop on game01. On 2026-11-30 the blocks were already saved on both hosts, and reloading UFW populated the empty chains.

## Tests

| Test | From | Command | Expected |
|---|---|---|---|
| BASE-05 | game01 via its lab interface | `timeout --verbose 3s bash -c 'true > /dev/tcp/10.20.27.122/9999'` while `nc -l 10.20.27.122 9999` is running on media01 | connection times out and `[UFW BLOCK]` in `journalctl -k` on media01 |
| PRX-02 | lab client | `curl -m5 http://10.20.27.122:8096` | timeout, `pp-docker-deny` in `journalctl -k` on media01 |
| PRX-01 | edge01 | `curl -I http://10.20.27.122:8096` | HTTP response |
