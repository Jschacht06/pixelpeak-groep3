# Proxmox network plan

- Every VM has exactly **one VirtIO NIC on the existing bridge `vmbr0`**. No extra bridges, no VLANs (assignment 5.2).
- The Proxmox management interface and uplink are not modified.
- All three VMs share one layer-2 segment. Segmentation is therefore enforced **on the hosts** (ufw), **in Tailscale** (policy), **in Traefik** (only routing to known backends) and **in Authentik** (groups), not by the Proxmox network. See [ADR-003](../docs/architecture/decisions/ADR-003-host-firewall.md).
- `edge01` is the trust boundary for web traffic, but it is **not** the default gateway or NAT router. All VMs use the lab gateway `10.20.0.1` for normal internet traffic (apt, image pulls).

```text
           lab 10.20.0.0/16 (vmbr0), gateway 10.20.0.1
   ───────────┬──────────────────┬──────────────────┬──────────
              │                  │                  │
        edge01 .121        media01 .122        game01 .123
   Traefik :80 DNS :53   backends only for    MC :25565 (lab+TS)
                          .121 (ufw)           map :8082 only .121
              └──────── Tailscale tailnet (each VM its own node) ─────
