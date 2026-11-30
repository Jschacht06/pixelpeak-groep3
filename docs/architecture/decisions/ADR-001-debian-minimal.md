# ADR-001: Debian 13 minimal install, no desktop

- Status: accepted
- Date: 28/11/2026

## Context
Assignment 6.1 asks for a clean Debian VM with only the necessary software. RAM and disk are tight (10.5 GB RAM for three VMs).

## Decision
Debian 13 (trixie) netinst, only "SSH server" and "standard system utilities" selected. Extra packages are installed by hand and listed in the installation runbook, so the install is reproducible.
