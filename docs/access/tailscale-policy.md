# Tailscale policy

One team tailnet. Every VM is its own node with its own tag. No subnet routes, no exit nodes. Anything not allowed below is denied (deny by omission).

## Who reaches what over Tailscale

| Who | edge01 (`tag:edge`) | media01 (`tag:media`) | game01 (`tag:game`) |
|---|---|---|---|
| every tailnet user (`autogroup:member`) | TCP 80, 443 (Traefik), 53 (DNS) | nothing | nothing |
| `group:minecraft` | same as everyone | nothing | TCP 25565 only |
| `group:it-admins` | + TCP 22 | TCP 22 | TCP 22 |


## Policy file

Paste in the admin console under **Access controls**. Replace the e-mail placeholders with the real Tailscale logins (do not commit real addresses here).

```json
{
  "groups": {
    "group:it-admins": ["login@example.com"],
    "group:minecraft": []
  },

  "tagOwners": {
    "tag:edge":  ["autogroup:admin"],
    "tag:media": ["autogroup:admin"],
    "tag:game":  ["autogroup:admin"]
  },

  "acls": [
    // Everyone on the tailnet: web entry point and DNS on edge01. Authentik decides the rest.
    { "action": "accept", "src": ["autogroup:member"], "dst": ["tag:edge:80,443"] },
    { "action": "accept", "src": ["autogroup:member"], "dst": ["tag:edge:53"] },

    // Only the Minecraft group: TCP 25565 on game01.
    { "action": "accept", "src": ["group:minecraft"], "proto": "tcp", "dst": ["tag:game:25565"] },

    // Only IT admins: SSH to the three servers.
    { "action": "accept", "src": ["group:it-admins"], "proto": "tcp", "dst": ["tag:edge:22", "tag:media:22", "tag:game:22"] }
  ]
}
```

## Split DNS

The project tailnet has `100.95.92.24` (edge01) as a custom nameserver restricted to `pixelpeak.test`. CoreDNS returns the edge01 Tailscale address for the web names and the game01 Tailscale address for `mc.pixelpeak.test`. [DNS-01](../testing/acceptance-tests.md#dns-01)

## Change log

| Date | Change | Why | Tested with |
|---|---|---|---|
| 2026-11-28 | first policy: tags, IT SSH, web/DNS on edge01, Minecraft group | remote admin access + least privilege | MGT-01 |
| 2026-11-30 | added the restricted nameserver for `pixelpeak.test` in the tailnet DNS settings | resolve project names over Tailscale | DNS-01 |
