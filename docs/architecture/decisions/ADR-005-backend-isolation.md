# ADR-005: web backends bound to the lab IP and only reachable from edge01

- Status: accepted
- Date: 28/11/2026

## Context
Traefik on edge01 must reach Jellyfin, Authentik, adminapp, join page (media01) and the map (game01). End users must not (PRX-02, PRX-03, WEB-02, MAP-03).

## Decision
Two layers:
1. Compose publishes backend ports only on the lab IP (`"10.20.27.122:8096:8096"`), never `0.0.0.0`, so they are not on the Tailscale IP or localhost aliases.
2. The ufw Docker block (`DOCKER-USER` chain, see [ADR-003](ADR-003-host-firewall.md)) drops any new connection from the lab network to a container unless it comes from edge01 (10.20.27.121).

PostgreSQL is never published at all; it lives on an internal Docker network shared only with Authentik server and worker.

## Consequences
Test from a lab client and from edge01: `nc -zv 10.20.27.122 8096` must fail from the client and succeed from edge01.
