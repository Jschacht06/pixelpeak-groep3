# Break-glass access


Jellyfin normally accepts users only through Authentik (OIDC, [JEL-01](../testing/acceptance-tests.md#jel-01)). If Authentik is down ([R-07](../testing/risk-register.md), [FAIL-01](../testing/acceptance-tests.md#fail-01)), new SSO logins fail on purpose. The local Jellyfin administrator `root` is the one way in for repairs.

## Who may use it

Only members of `group:it-admins`. Using it needs both:

- a personal Linux account with an SSH key on edge01, and
- the `root` password, which is kept in the team password manager and never in Git, screenshots or chat.

## How

1. On Windows with Tailscale connected, open the tunnel through edge01 and keep the terminal open ([runbook §11](../operations/installation-runbook.md#11-configure-jellyfin-for-authentik)):

   ```powershell
   ssh -N -o ExitOnForwardFailure=yes -L 127.0.0.1:18096:10.20.27.122:8096 <your-user>@100.95.92.24
   ```

2. Open `http://127.0.0.1:18096/` and log in with the local form as `root`.
3. Do only the repair that is needed, then sign out and close the tunnel.

The tunnel works without Traefik or Authentik because edge01 is the only host allowed to reach media01 on TCP 8096 ([PRX-02](../testing/acceptance-tests.md#prx-02)).

## Rules

- Never log in as `root` through **Sign in with Authentik**. The SSO plugin overwrites the permissions of an existing Jellyfin user with the same name.
- Create no other local Jellyfin users. Everyone else comes in through Authentik.
- Log every use in the [process dossier](../process-dossier.md): date, who, why, what was changed.
- Change the `root` password after every use and update the password manager.

## Authentik itself

If Authentik is reachable but `akadmin` is needed, use `http://auth.pixelpeak.test/if/admin/`. If the Authentik containers are down, an IT admin restarts them over SSH on media01 (`sudo docker compose ps` and `sudo docker compose up -d` in the Authentik folder). There is no separate Authentik break-glass account.
