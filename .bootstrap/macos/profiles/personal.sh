#!/usr/bin/env bash
#
# .bootstrap/macos/profiles/personal.sh - my own Mac

# shellcheck disable=SC2034
SETUP_GITEA=1
INSTALL_CLAUDE=1
CLONE_ACTIVE_REPOS=1
CASK_MANIFESTS+=(packages/casks-personal.txt)
