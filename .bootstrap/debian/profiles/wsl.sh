#!/usr/bin/env bash
#
# .bootstrap/debian/profiles/wsl.sh - a Debian distro in WSL2 on Windows: the same shell and dev tools as the Mac.
#
# It skips the access and health modules because Windows Firewall filters its traffic and it doesn't run sshd.

# shellcheck disable=SC2034
MODULES=(wsl base devtools users repos)

INSTALL_CLAUDE=1
SETUP_GITEA=1
CLONE_ACTIVE_REPOS=1
