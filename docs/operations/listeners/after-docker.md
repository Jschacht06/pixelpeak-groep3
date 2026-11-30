# Post-Docker listener inventory

Arthur ran `sudo ss -tulpn` on all three VMs on 2026-11-30 after installing Docker and running `sudo docker run --rm hello-world`.

| VM | `sshd` TCP on wildcard IPv4 and IPv6 | `tailscaled` UDP on wildcard IPv4 and IPv6 | `tailscaled` TCP on `tailscale0` IPv4 | `tailscaled` TCP on `tailscale0` IPv6 |
|---|---|---|---|---|
| `edge01` | 22 | 41641 | 47761 | 34330 |
| `media01` | 22 | 41641 | 35195 | 63174 |
| `game01` | 22 | 41641 | 39638 | 58099 |

The processes, addresses, protocols and ports matched the [pre-Docker inventory](before-docker.md) on all three VMs. The comparison checks host TCP and UDP listeners at this stage. Backend isolation will be tested once services publish ports.
