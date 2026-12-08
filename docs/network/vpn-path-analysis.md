# VPN path analysis

_Measured 2026-12-08 by Juha on the laptop (eduroam and a phone hotspot) and edge01._

Tailscale tries to connect two nodes directly with WireGuard over UDP (NAT traversal). If that fails, it sends the same WireGuard packets through a DERP relay over HTTPS (TCP 443). Traffic is end-to-end encrypted either way. A relay only adds latency and sees metadata. [Tailscale: how NAT traversal works](https://tailscale.com/blog/how-nat-traversal-works), [DERP servers](https://tailscale.com/kb/1232/derp-servers)

## Measurements

Commands: `tailscale netcheck`, `tailscale ping <vm>`, `tailscale status`. Public addresses are left out of this document.

### NAT and UDP per side

| Node | Network | UDP out | NAT behaviour | Nearest DERP |
|---|---|---|---|---|
| laptop-juha (Windows) | eduroam `10.195.x` (gateway `10.195.208.1`) | **false** | not measurable without UDP | Amsterdam, 16.6 ms |
| laptop-juha (Windows) | phone hotspot `172.20.10.x` (mobile network, IPv4 and IPv6) | true | `MappingVariesByDestIP: false` (easy NAT) | Frankfurt, 122.7 ms |
| edge01 | lab `10.20.0.0/16`, gateway `10.20.0.1` | true | `MappingVariesByDestIP: false` (easy NAT, one public address) | Frankfurt 16.1 ms, Amsterdam 16.2 ms, London 16.2 ms |
| media01 (13:19 CET) | lab, same gateway and same public address as edge01 | true | `MappingVariesByDestIP: false` | Amsterdam 14.9 ms, Frankfurt 16.3 ms, London 16.9 ms |

### Paths from the laptop (13:05 CET)

| Target | Path | Latency (5 pings) |
|---|---|---|
| edge01 `100.95.92.24` | DERP Amsterdam | 33 to 39 ms |
| media01 `100.117.86.0` | DERP Frankfurt | 38 to 51 ms (first ping 114 ms) |
| game01 `100.74.79.75` | DERP Amsterdam | 34 to 48 ms |

### Paths from the laptop on the phone hotspot (13:10 CET)

| Target | Path | Latency (6 pings) |
|---|---|---|
| edge01 `100.95.92.24` | DERP Amsterdam | 79 to 105 ms |

Both sides now had UDP and an easy NAT, but the pings still went through DERP. A retest at 13:12 CET with `tailscale ping --c 20 edge01`, after waiting on the hotspot, stayed on DERP Amsterdam for all 20 pongs. It ended with `direct connection not established`. Latency was 55 to 222 ms with spikes of 0.6 to 4.5 s. The base latency comes from the mobile network itself (122 ms to the nearest DERP region alone). The spikes come from relaying over TCP on a mobile link: one lost packet holds up the ones behind it.

On edge01, `tailscale status` showed the laptop and Arthur's device (`msi-stealth-16`, on the same `10.195.x` Wi-Fi earlier the same day) both on `relay "ams"`. The desktop was offline.

## Why every path is relayed

- The lab side allows outgoing UDP and has an easy NAT, so edge01 could take a direct path.
- eduroam blocks outgoing UDP for this client (`UDP: false`). Without UDP no hole punching is possible, so Tailscale falls back to DERP over TCP 443, which the network allows.
- On the phone hotspot both ends had UDP and an easy NAT, yet no direct path formed. Hole punching needs incoming UDP to be let through on both sides once each end has sent a packet. The most likely cause is filtering in front of the lab: the school's perimeter firewall drops incoming UDP to the lab even though outgoing UDP works. Filtering by the mobile carrier (carrier-grade NAT) is the other possibility. We cannot see inside either network to tell them apart.
- Conclusion: in this lab every external client ends up on DERP. On eduroam the client network forces it, because UDP is blocked. On the hotspot the hole punch fails, most likely at the lab side. The design copes with this because DERP over TCP 443 works everywhere, at the cost of latency and jitter.

## Why different relay regions

Each node picks a home DERP region, the one with the lowest latency. Relayed packets go through the home region of the receiving node. For edge01, Frankfurt, Amsterdam and London are within 0.1 ms of each other. Tailscale keeps the region it already has unless another is clearly better, so the home region is effectively arbitrary among those three. That is how media01 ended up on Frankfurt while edge01 and game01 went through Amsterdam, although all three VMs sit in the same lab. The netcheck results confirm it: at the time of measuring, media01's nearest region was Amsterdam and edge01's was Frankfurt, the opposite of the regions their traffic actually used. Both VMs share one public address, so the whole lab sits behind the same NAT.

## Who sees which peers

`tailscale status` on edge01 lists only the clients that may reach it, not media01 or game01. The policy has no rule between the VMs over Tailscale; they talk over the lab network. Tailscale only shows a node the peers that the policy connects it to. The same effect appeared in [VPN-04](../testing/acceptance-tests.md#vpn-04): as a playtester, Arthur's device had no Tailscale path to media01, so Windows sent that probe over Wi-Fi instead.

## Visibility table

| Party | Sees | Does not see |
|---|---|---|
| Tailscale coordination server | node names, Tailscale IPs, public endpoints, login identities, the policy, online status | traffic content (it only distributes keys and the policy) |
| DERP relay (ams, fra) | encrypted WireGuard packets, the public IP of both ends, timing and volume | content, Tailscale IPs inside the tunnel, which service is used |
| Client Wi-Fi network | that the device talks to a DERP server on TCP 443, volume, timing | content, destination VM, which service |
| Lab network / school | edge01's outgoing connections to DERP and to the coordination server; normal lab traffic between the VMs | content of the Tailscale tunnel |
| ISP of the client | the same as the client Wi-Fi network | content |
| PixelPeak services (Traefik, Jellyfin) | the client's Tailscale IP, e.g. `100.66.166.117` in the Jellyfin log | the client's real public IP |

## Effect on the services

- Jellyfin: on eduroam, 35 to 50 ms through a relay had no noticeable effect on Direct Play of a short clip. Bandwidth through DERP is limited, so large files may buffer, especially on a mobile network.
- Minecraft: 35 to 50 ms through a relay is playable. On the hotspot, spikes of several seconds would cause rubber-banding.

## Still to measure

- [x] Name the client network: eduroam.
- [x] Direct comparison on the hotspot: 20 pings stayed on DERP, `direct connection not established`.
- [x] `tailscale netcheck` on media01: nearest Amsterdam at 13:19, while its traffic used Frankfurt (sticky home region).
