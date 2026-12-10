# User lifecycle

Every external user goes through four states. Access is granted per layer (network, identity, application, see [overview.md](../architecture/overview.md)), so each step lists every system that changes.

```
invited → pending → approved → deactivated
```

## 1. Invited

An IT admin creates a time-limited, single-use invitation for the `pixel-peak-enrollment` flow in Authentik and sends the link to the person directly. Invitation links are never put in Git. Invalid, expired and reused invitations are refused ([IAM-04](../testing/acceptance-tests.md#iam-04)). [Runbook §10](../operations/installation-runbook.md#10-create-the-authentik-groups-and-enrollment-flow)

## 2. Pending

Redeeming the invitation creates an active External user in `pp-pending-players` ([IAM-03](../testing/acceptance-tests.md#iam-03)). A pending user has no access anywhere:

| Layer | State |
|---|---|
| Tailscale | not invited |
| Authentik | External user, no application bindings; Jellyfin denied ([IAM-05](../testing/acceptance-tests.md#iam-05)) |
| Minecraft | not on the whitelist |
| Map, admin app | not in `pp-map-viewers` or `pp-it-admins`; denied by forward auth ([IAM-05](../testing/acceptance-tests.md#iam-05)) |

## 3. Approved

An IT admin decides which role the person gets and changes only the matching systems.

| Role | Authentik | Tailscale | Application |
|---|---|---|---|
| Media user | move from `pp-pending-players` to `pp-media-users` | invite, no extra group | Jellyfin account is created at first SSO login ([JEL-01](../testing/acceptance-tests.md#jel-01)) |
| Playtester | move to `pp-playtesters` | invite and add to `group:minecraft` | add the Java profile to the whitelist ([runbook §5](../operations/installation-runbook.md#manage-the-minecraft-whitelist)) |
| Map viewer | move to `pp-map-viewers` | invite, no extra group | none, forward auth checks the group ([MAP-01](../testing/acceptance-tests.md#map-01)) |

Remove the user from `pp-pending-players` in the same step. Group membership is what grants access: a user outside `pp-media-users` gets no Jellyfin access ([JEL-02](../testing/acceptance-tests.md#jel-02)).

## 4. Deactivated

When someone leaves or misbehaves, an IT admin does all of the following on the same day:

1. Authentik: deactivate the user (do not delete, so the audit trail stays) and remove them from their groups.
2. Authentik: check under the user's **Sessions** and tokens that nothing is left active.
3. Tailscale: remove the user from `group:minecraft` and from the tailnet.
4. Minecraft: `whitelist remove <JavaName>` on game01. The [whitelist removal test](../testing/acceptance-tests.md#minecraft-whitelist-removal-and-restoration) verified that removing the Java profile ended the current session and blocked rejoining.
5. Jellyfin: disable the user's account under **Dashboard > Users** and refresh the existing viewer session to verify access is revoked. In the [deactivation check](../testing/acceptance-tests.md#jellyfin-deactivation-check), disabling the Jellyfin account signed the viewer out on refresh.
6. Record the date and reason in the process dossier.

## Tests

- Done: [IAM-06](../testing/acceptance-tests.md#iam-06) (approval as map viewer and offboarding of `pp-test-pending`, 2026-12-08), [IAM-03](../testing/acceptance-tests.md#iam-03), [IAM-04](../testing/acceptance-tests.md#iam-04), [JEL-01](../testing/acceptance-tests.md#jel-01), [JEL-02](../testing/acceptance-tests.md#jel-02), [IAM-05](../testing/acceptance-tests.md#iam-05), [IAM-01](../testing/acceptance-tests.md#iam-01), [MAP-01](../testing/acceptance-tests.md#map-01), [MAP-02](../testing/acceptance-tests.md#map-02).
