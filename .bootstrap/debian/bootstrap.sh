#!/usr/bin/env bash
# .bootstrap/debian/bootstrap.sh - bootstrap a new Debian machine
#
# Usage: bootstrap.sh --<profile> [--only <module>]

# shellcheck disable=SC2034
set -euo pipefail

cd "$(dirname "$0")"

APPS_USER="apps"
APPS_DIR="/home/${APPS_USER}"
USERNAME="$(whoami)"
USER_HOME="$(getent passwd "$USERNAME" | cut -d: -f6)"
CODE_DIR="${CODE_DIR:-$USER_HOME/code}"
DOTFILES_REPO="ismailshak/dotfiles"

# mise reads its config from this checkout because the dotfiles clone needs gh, and mise installs gh.
REPO_DIR="$(cd ../.. && pwd)"
MISE_GLOBAL_CONFIG_FILE="$REPO_DIR/.config/mise/config.toml"
export MISE_GLOBAL_CONFIG_FILE

# shellcheck source=./.bootstrap/lib.sh
source ../lib.sh

# shellcheck source=./.bootstrap/debian/lib.sh
source lib.sh

select_profile "$@"

# The profile sets MODULES and the variables the modules read.
# shellcheck source=/dev/null
source "profiles/$PROFILE.sh"

# 1 installs the mise tools for all users. 0 installs them in the user's home.
MISE_SYSTEM_WIDE="${MISE_SYSTEM_WIDE:-0}"
if [[ $MISE_SYSTEM_WIDE == 1 ]]; then
  export PATH="/usr/local/share/mise/shims:$PATH"
else
  export PATH="$USER_HOME/.local/share/mise/shims:$PATH"
fi

INSTALL_CLAUDE="${INSTALL_CLAUDE:-0}"

SETUP_GITEA="${SETUP_GITEA:-0}"

# 0 clones only the neovim config.
CLONE_ACTIVE_REPOS="${CLONE_ACTIVE_REPOS:-0}"

run_modules "${ARGS[@]}"
