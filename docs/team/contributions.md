# Contributions and reflection

The overview uses the project commits, process dossier and acceptance tests. Both team members can add work that took place outside the repository when they review it.

## Juha Schacht

- **Proxmox and host security.** Provisioned the three Debian VMs, documented the lab IP plan and resource budget, configured SSH and UFW, and added scripts for admin accounts and shared repository access. Verified the VM inventory and resource use, restricted SSH with `AllowGroups`, and added Docker log rotation. [Baseline and architecture](https://github.com/Jschacht06/pixelpeak-groep3/commit/f2d3a4d80defefb5f5a2ae90f43525e3c7c46593) · [Setup scripts](https://github.com/Jschacht06/pixelpeak-groep3/commit/b55b4932f173788bd28e42fea92215afa8248f15) · [Host verification](https://github.com/Jschacht06/pixelpeak-groep3/commit/f9848c72ad772b526f0320a6ff9b9194c9b33f13)
- **Tailscale policy and path analysis.** Set up the three tagged nodes, configured the project access rules, and documented the primary and backup admin roles. Measured Tailscale paths from two client networks and documented the observed DERP relay behavior. [Tailscale policy](../access/tailscale-policy.md) · [VPN path analysis](../network/vpn-path-analysis.md)
- **Jellyfin proxy and OIDC integration.** Activated the Jellyfin route, applied the known proxy setting, and verified client IP logging, Direct Play and WebSockets through Traefik. Configured Jellyfin SSO in Authentik, diagnosed and fixed the OIDC discovery error, and verified the media and playtester access outcomes. Documented local break-glass access. [Proxy checks](https://github.com/Jschacht06/pixelpeak-groep3/commit/c06a656dd8be84193fa7afaf6e91d9cd1224567f) · [OIDC integration](https://github.com/Jschacht06/pixelpeak-groep3/commit/a8496ba14e0652965f86ca2c15ba5badb06cf1fa) · [Break-glass procedure](../access/break-glass.md)
- **Forward auth, MFA and lifecycle.** Deployed the admin app, connected the admin and map routes to the Authentik outpost, and added the TOTP step-up flow for the admin app. Verified the role restrictions, identity-header stripping and behavior during an Authentik outage. Documented the account lifecycle and tested map approval and offboarding. [Admin app and TOTP](https://github.com/Jschacht06/pixelpeak-groep3/commit/4292c38bda05f1576462392d7382b9e50f7b212b) · [Forward-auth deployment](https://github.com/Jschacht06/pixelpeak-groep3/commit/97ff861811c5ae159e4717879cf8a0784ff20d3a) · [IAM-06](../testing/acceptance-tests.md#iam-06)

## Arthur Brassaert

- **Container baseline and DNS.** Installed Docker Engine and Compose on all three VMs, captured listener inventories, and verified the host firewall and Docker forwarding rules. Deployed CoreDNS on `edge01`, added the restricted `pixelpeak.test` nameserver, and checked resolution over Tailscale and from the lab side via NetBird. [Docker baseline](https://github.com/Jschacht06/pixelpeak-groep3/commit/5d480c09af006d24cbd944d4d3eee589208aa14a) · [CoreDNS deployment](https://github.com/Jschacht06/pixelpeak-groep3/commit/a60cf3e318ab84c52b3725cf87e5413efdb561a2) · [DNS-01](../testing/acceptance-tests.md#dns-01)
- **Minecraft and the map backend.** Deployed Minecraft Java on `game01` with a persistent world and whitelist. Verified joins on both access paths, whitelist denial and persistence across a restart. Added the static world map renderer and web service, then checked backend isolation. [Minecraft deployment](https://github.com/Jschacht06/pixelpeak-groep3/commit/5f9de63429e8e09312b7386b1a52d49584dc270f) · [Map deployment](https://github.com/Jschacht06/pixelpeak-groep3/commit/8c7bc870aa5082f0fc206044d2dd0959d2bbba48) · [MC-01](../testing/acceptance-tests.md#mc-01)
- **Initial web and identity deployment.** Deployed Traefik, the join page and the Jellyfin backend, then checked direct backend isolation. Deployed Authentik with isolated PostgreSQL, created the project groups and test identities, and tested invitation enrollment and rejection. [Traefik and join page](https://github.com/Jschacht06/pixelpeak-groep3/commit/3cc44ec1703814159288850508e4bf6843bf0ea9) · [Jellyfin backend](https://github.com/Jschacht06/pixelpeak-groep3/commit/4037b0197c392f98ad9848504e384d65b0316b77) · [Authentik deployment](https://github.com/Jschacht06/pixelpeak-groep3/commit/3157a14225ee7b6a72a219e10330889e46898baa) · [IAM-03](../testing/acceptance-tests.md#iam-03) · [IAM-04](../testing/acceptance-tests.md#iam-04)
- **Final verification and documentation.** Tested guest isolation, Jellyfin sign-in and playback, existing-session behavior during an Authentik outage, and Jellyfin account revocation. Verified Minecraft whitelist removal and restoration, checked map permissions with separate test roles, and captured Authentik audit evidence. Consolidated the final acceptance results, architecture diagram and Jellyfin incident report. [Final acceptance checks](../process-dossier.md#14-final-acceptance-checks) · [Architecture diagram](../architecture/overview.md#lab-topology) · [Incident report](../operations/incident-report.md)

## Shared verification

- **Playtester network access.** Juha temporarily applied the playtester policy to Arthur's tailnet identity. Arthur verified proxy and Minecraft reachability and checked that a playtester could not get an SSH shell. Juha restored Arthur's admin group after the test. [VPN-04](../testing/acceptance-tests.md#vpn-04)
- **Web service integration.** Arthur deployed the Jellyfin and world map backends and checked their network exposure. Juha tested playback and role restrictions through the protected routes. Arthur later retested the map roles and both sides of the Jellyfin group check. [PRX-01](../testing/acceptance-tests.md#prx-01) · [MAP-01](../testing/acceptance-tests.md#map-01) · [Audit evidence](../testing/acceptance-tests.md#authentik-audit-evidence)

## Reflection per member

### Juha Schacht

Het was wel tof om eens uit te zoeken wat je allemaal kan met Tailscale, naast het gewoon als VPN gebruiken. Ik had dit nog nooit gedaan, op misschien een ACL na. Het is wel cool om te zien wat je er allemaal mee kan en hoe geavanceerd je ermee kan gaan.

Net zoals Arthur wist ik voor dit project niks van authentik, maar het leek me wel interessant. Nu weet ik al een stuk beter hoe het werkt en wat je er allemaal mee kan. Het lijkt me een enorm handige tool om in andere projecten te implementeren en misschien ook in mijn setup thuis.

### Arthur Brassaert

Voor dit project had ik Authentik nog nooit gebruikt en wist ik amper wat je ermee kon. Ik vond het cool dat we er uitnodigingen en toegangsrechten mee kunnen regelen, ermee kunnen inloggen op Jellyfin en via forward auth de wereldkaart en de beheerapp kunnen beveiligen.

Tijdens het testen zag ik dat Authentik nieuwe aanmeldingen blokkeerde zodra ik het account uitschakelde. De open sessie stopte toen ik het account ook in Jellyfin uitschakelde en de pagina vernieuwde. Ik ken nu vooral de basis van Jellyfin, maar voor volgende projecten en eigen gebruik wil ik nog eens uitzoeken wat je er verder allemaal mee kunt doen.
