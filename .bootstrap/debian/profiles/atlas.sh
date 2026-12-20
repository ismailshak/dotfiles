#!/usr/bin/env bash
#
# .bootstrap/debian/profiles/atlas.sh - the home server: dev tools, key-only SSH, Tailscale, secrets, the Docker Compose stack and backups.
#
# devtools runs before apps and backups because they need Docker.

# shellcheck disable=SC2034
MODULES=(base devtools users access secrets apps health backups)

# Installs the mise tools for all users: root runs restic and the apps user runs sops
MISE_SYSTEM_WIDE=1
