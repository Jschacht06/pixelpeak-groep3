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
sudo iptables -L DOCKER-USER -n     # shows the container rules
```

The block (`<host>/host/ufw-docker.rules`) says: from the lab network, only edge01 (10.20.27.121) may open new connections to containers. On game01, Minecraft 25565 is the exception. Traffic over Tailscale is filtered by the Tailscale policy instead.

## Tests

| Test | From | Command | Expected |
|---|---|---|---|
| BASE-05 | lab client / NetBird laptop | `nc -zv -w3 10.20.27.122 9999` (with `nc -l 9999` on media01) | timeout |
| PRX-02 | lab client | `curl -m5 http://10.20.27.122:8096` | timeout, `pp-docker-deny` in `journalctl -k` on media01 |
| PRX-01 | edge01 | `curl -I http://10.20.27.122:8096` | HTTP response |
