# Incident report — Jellyfin SSO discovery failure

**Date** 2026-12-08. **Investigator** Juha. **Status** Resolved in the lab.

## Symptom and impact

Jellyfin loaded through Traefik, but **Sign in with Authentik** returned `Error processing request.` during OIDC setup. Media users could not start a new SSO session. Local admin sign-in and playback through Traefik had already been verified before the SSO attempt. [Process dossier](../process-dossier.md#11-jellyfin-browser-setup) · [PRX-01](../testing/acceptance-tests.md#prx-01)

## Expected flow

The Tailscale client resolves `jellyfin.pixelpeak.test` to `edge01`. Traefik forwards the request to Jellyfin on `media01`. The SSO plugin reads the `jellyfin` issuer metadata from Authentik and redirects the browser for sign-in. Authentik allows members of `pp-media-users` and returns them to the registered callback. Jellyfin creates or reuses their media account, with access to the test library. [OIDC runbook](installation-runbook.md#11-configure-jellyfin-for-authentik)

## Investigation

| Order | Hypothesis | Evidence |
|---|---|---|
| 1 | DNS or Tailscale pointed the client at the wrong host. | The earlier split-DNS check returned the `edge01` Tailscale IP for Jellyfin. The browser reached Jellyfin through that route. [DNS-01](../testing/acceptance-tests.md#dns-01) |
| 2 | Traefik could not reach the Jellyfin backend. | The same day's route check returned HTTP `200` from `/health`. The local admin played the clip through Traefik and the WebSocket request upgraded with `101`. [PRX-01](../testing/acceptance-tests.md#prx-01) |
| 3 | The Authentik route or application policy was responsible. | A same-day readiness check returned HTTP `200` through Traefik. For the failed sign-in, the Jellyfin log narrowed the failure to issuer discovery before the browser reached Authentik's application policy. [PRX-01](../testing/acceptance-tests.md#prx-01) · [Process dossier](../process-dossier.md#12-jellyfin-oidc-with-authentik) |
| 4 | The SSO plugin's effective provider settings blocked discovery. | Jellyfin logged `Error loading discovery document` and `HTTPS required`. Juha found two provider blocks in `SSO-Auth.xml`. The duplicate had `DisableHttps` set to `true`. The `authentik` entry called by the sign-in button still had the HTTPS requirement. [Process dossier](../process-dossier.md#12-jellyfin-oidc-with-authentik) |

The route probe used `curl.exe` against `http://jellyfin.pixelpeak.test/health`. For a recurrence, inspect the Jellyfin container log and display only the relevant provider settings on `media01`. Run these commands from `/opt/pixelpeak-groep3/media01`.

```bash
sudo docker compose logs --tail 200 jellyfin | grep -F 'HTTPS required'
sudo docker compose exec -T jellyfin grep -n -iE 'DisableHttps|OidEndpoint' /config/plugins/configurations/SSO-Auth.xml
```

## Root cause and recovery

The configured Authentik issuer used plain HTTP inside the lab. The plugin's OIDC client required HTTPS for discovery on the `authentik` provider used by the sign-in button. A duplicate provider received the lab exception first, so that edit left the active provider requiring HTTPS.

Juha saved `DisableHttps=true` on the active `authentik` provider and removed the duplicate. The browser then redirected to Authentik. The HTTP exception is tracked as a lab risk. [R-09](../testing/risk-register.md)

## Postchecks

- On 2026-12-08 at about 12:07 CET, `pp-test-media` signed in through Authentik and played `PixelPeak-Test`. The provisioned account had regular media access. [JEL-01](../testing/acceptance-tests.md#jel-01)
- At about 12:09 CET, Authentik denied `pp-test-playtester` and Jellyfin created no user for that account. [JEL-02](../testing/acceptance-tests.md#jel-02)
- On 2026-12-10, Arthur repeated sign-in and playback with the enforced and dry-run bindings active. Authentik logged `passing: true` for `pp-test-media` and `passing: false` for `pp-test-playtester`. [Audit evidence](../testing/acceptance-tests.md#authentik-audit-evidence)

## Prevention and follow-up

- During setup, match the provider name in the sign-in button, the stored plugin settings and the Authentik callback URI. Verify that there is one `authentik` provider block and check the effective discovery setting before testing sign-in. [OIDC runbook](installation-runbook.md#11-configure-jellyfin-for-authentik)
- After a Jellyfin, plugin or provider change, rerun the allowed and denied sign-ins and check playback for the allowed account. Track plugin compatibility and the HTTP exception in [R-08 and R-09](../testing/risk-register.md). A production deployment uses HTTPS for the issuer and enables the plugin's HTTPS requirement.
