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
- Planned (update when done): check the Proxmox host's address, gateway and free addresses in our block; created edge01, media01 and game01 with `qm create` (commands in the runbook so it is reproducible).
- Why: see [ADR-001](architecture/decisions/ADR-001-debian-minimal.md), [ADR-002](architecture/decisions/ADR-002-ip-plan.md), [resource budget](architecture/resource-budget.md).
- Checks: _paste conflict check result, `qm list`, `pvesm status` (redacted where needed)_
- Problems and fixes: _fill in, e.g. storage name differed, ISO checksum, installer network detection_
- Commits / tags: _fill in_

### 2. Host security baseline

- Date / who: 2026-11-28, Juha
- Done so far: personal non-root user with sudo and an SSH key on each VM; root login over SSH disabled. Git on the VMs uses a fine-grained token scoped to this repo only.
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
- Still to do: listener inventory, verify the Docker block once Docker runs.

### 2b. Tailscale nodes (started early, for remote access)

- Date / who: 2026-11-28, Juha
- What we did: added `tagOwners` for `tag:edge`, `tag:media`, `tag:game` to the tailnet policy; installed Tailscale on each VM (`install.sh`, as in course Ch5) and joined with `tailscale up --hostname=<vm> --advertise-tags=tag:<role>` (tags as in Ch6). Laptop joined the same tailnet.
- Result: edge01 100.95.92.24, media01 100.117.86.0, game01 100.74.79.75, all tagged, key expiry disabled (default for tagged nodes). Client 1.104.7.
- Problem and fix: `apt install curl` failed because DNS didn't work. Cause: `nameserver 10.20.0.1` had been added to `/etc/network/interfaces`, which ifupdown ignores, so `/etc/resolv.conf` had no working resolver. Fix: removed the line, wrote `nameserver 10.20.0.1` to `/etc/resolv.conf`. Check: `getent hosts deb.debian.org` returns an address.
- Tailnet policy: the tailnet had no allow-all rule, so nothing was reachable at first. Added grants (see [tailscale-policy](access/tailscale-policy.md)): everyone → edge01 80/443/53, `group:minecraft` → game01 25565, `group:it-admins` → SSH on all three.
- Problem and fix: SSH over Tailscale timed out. The SSH grant used `autogroup:it-admin` (Tailscale's built-in IT-admin role) instead of our `group:it-admins`; fixed.
- Problem and fix: desktop (no NetBird, Tailscale only) still timed out right after joining. `tailscale ping` worked (direct path), `Test-NetConnection 100.95.92.24 -Port 22` later succeeded; SSH works via the Tailscale IP. Lab IPs are not reachable from the desktop, as intended (no subnet router). MagicDNS names don't resolve on the desktop (Tailscale health warning: DNS config locked by another process), so we use an SSH config with the 100.x addresses.
- Evidence MGT-01: IT admin SSH to edge01 over Tailscale from laptop and desktop, 2026-11-28.
- Still to do: Split DNS.
- Planned (update when done): created one personal admin account per team member with `scripts/add-it-admin.sh` (user + SSH key + groups `sudo`, `ssh-admins`), hardened sshd, set up ufw ([host-firewall.md](operations/host-firewall.md)). First drafted nftables, switched to ufw because the team knows it better; ufw needs an extra Docker block (ADR-003).
- Why: [ADR-003](architecture/decisions/ADR-003-host-firewall.md); assignment 6.1. Temporary wider SSH scope is risk R-01.
- Checks: MGT-01, BASE-03, BASE-04, BASE-05. Listener inventory `*-before-docker.txt`.
- Problems and fixes:
- Commits / tags:

### 3. Docker and Compose

- Date / who:
- What we did: installed Docker Engine + Compose v2 from Docker's official apt repo on all three VMs. Versions: _fill in from `docker version` and `docker compose version`_.
- Why: Docker's official apt repo gives current Docker Engine + Compose v2.
- Checks: BASE-06; listener inventory `*-after-docker.txt` (compare with before: Docker itself should add no listening port).
- Problems and fixes:
- Commits / tags:

---

## Sources used

| Source | Used for |
|---|---|
| ufw manual (`man ufw`, `/etc/ufw/after.rules`) | host firewall rules |
| Docker docs "Install Docker Engine on Debian" | apt repo setup for Docker |
| Docker docs "Packet filtering and firewalls" | why published ports bypass INPUT (ADR-005) |
| _add more as you go_ | |

## Reflection (week 11)

_What would we do differently? What would we change for production?_
