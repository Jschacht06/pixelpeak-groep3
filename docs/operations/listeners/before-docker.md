# Pre-Docker listener inventory

Arthur ran `sudo ss -tulpn` on all three VMs on 2026-11-30 before installing Docker. The Tailscale TCP listeners were bound to `tailscale0` addresses.

| VM | `sshd` TCP on wildcard IPv4 and IPv6 | `tailscaled` UDP on wildcard IPv4 and IPv6 | `tailscaled` TCP on `tailscale0` IPv4 | `tailscaled` TCP on `tailscale0` IPv6 |
|---|---|---|---|---|
| `edge01` | 22 | 41641 | 47761 | 34330 |
| `media01` | 22 | 41641 | 35195 | 63174 |
| `game01` | 22 | 41641 | 39638 | 58099 |

See the [post-Docker inventory and comparison](after-docker.md).
