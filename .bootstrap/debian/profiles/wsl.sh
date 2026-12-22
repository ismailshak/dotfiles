#!/usr/bin/env bash
#
# .bootstrap/debian/profiles/wsl.sh - a Debian distro in WSL2 on Windows: the same shell and dev tools as the Mac.
#
# No access, health, secrets, apps or backups: Windows Firewall decides what reaches the distro, and it runs no sshd.

# shellcheck disable=SC2034
MODULES=(wsl base devtools users repos)

INSTALL_CLAUDE=1
SETUP_GITEA=1
