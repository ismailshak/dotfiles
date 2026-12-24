#!/usr/bin/env bash
# .bootstrap/macos/bootstrap.sh - bootstrap a new Mac
#
# Usage: bootstrap.sh --<profile> [--only <module>]

# shellcheck disable=SC2034
set -euo pipefail

cd "$(dirname "$0")"

USER_HOME="$HOME"
CODE_DIR="${CODE_DIR:-$USER_HOME/code}"
DOTFILES_REPO="ismailshak/dotfiles"

# mise reads its config from this checkout because the dotfiles clone needs gh, and mise installs gh.
REPO_DIR="$(cd ../.. && pwd)"
MISE_GLOBAL_CONFIG_FILE="$REPO_DIR/.config/mise/config.toml"
export MISE_GLOBAL_CONFIG_FILE
export PATH="$USER_HOME/.local/share/mise/shims:$USER_HOME/.local/bin:$PATH"

# shellcheck source=./.bootstrap/lib.sh
source ../lib.sh

select_profile "$@"

MODULES=(packages settings apps repos manual)

# What a profile can change:
# SETUP_GITEA=1 logs tea in to Gitea and uploads an SSH key
# INSTALL_CLAUDE=1 installs Claude Code for the user
# CLONE_ACTIVE_REPOS=1 clones the active GitHub repos as well as the neovim config
# CASK_MANIFESTS lists the files of casks to install
SETUP_GITEA=0
INSTALL_CLAUDE=0
CLONE_ACTIVE_REPOS=0
CASK_MANIFESTS=(packages/casks.txt)

# shellcheck source=/dev/null
source "profiles/$PROFILE.sh"

# macOS ships bash 3.2, where expanding an empty array under set -u is an error.
run_modules ${ARGS[@]+"${ARGS[@]}"}
