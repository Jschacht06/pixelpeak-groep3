# ADR-002: fixed IPs in the group block, lab mask /16

- Status: accepted
- Date: 28/11/2026

## Context
Our group owns 10.20.27.120 to .129 inside 10.20.0.0/16. The assignment forbids /28, /29 or /24 masks.

## Decision
Static addresses .121 edge01, .122 media01, .123 game01, mask /16, gateway 10.20.0.1. .120 is the Proxmox machine. .124 to .129 are reserve.

## Consequences
The ufw Docker rules on media01 and game01 trust source 10.20.27.121. If edge01's IP changes, those rules must change too (risk R-03).
