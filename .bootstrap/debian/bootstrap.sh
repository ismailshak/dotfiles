#!/usr/bin/env bash
# .bootstrap/debian/bootstrap.sh - bootstrap a new Debian machine
#
# Usage: bootstrap.sh --<profile> [--only <module>]
# (initiated by install.sh)

# shellcheck disable=SC2034
set -euo pipefail

cd "$(dirname "$0")"

PROFILES=(profiles/*.sh)
PROFILES=("${PROFILES[@]#profiles/}")
PROFILES=("${PROFILES[@]%.sh}")

# There is no default profile, so running on the wrong machine stops here instead of building another one
SELECTED=()
ARGS=()
while (($#)); do
  if [[ $1 == --* && -f profiles/${1#--}.sh ]]; then
    SELECTED+=("${1#--}")
  else
    ARGS+=("$1")
  fi
  shift
done

if ((${#SELECTED[@]} != 1)); then
  echo "Pass exactly one profile flag. Profiles: ${PROFILES[*]/#/--}"
  exit 1
fi
PROFILE=${SELECTED[0]}

APPS_USER="apps"
APPS_DIR="/home/${APPS_USER}"
USERNAME="$(whoami)"
USER_HOME="$(getent passwd "$USERNAME" | cut -d: -f6)"
CODE_DIR="${CODE_DIR:-$USER_HOME/code}"
DOTFILES_REPO="ismailshak/dotfiles"

# mise reads the tool list from this checkout. gh is a mise tool and is needed to clone the dotfiles.
# /etc/mise/config.toml and ~/.config/mise can only be linked after that clone.
REPO_DIR="$(cd ../.. && pwd)"
MISE_GLOBAL_CONFIG_FILE="$REPO_DIR/.config/mise/config.toml"
export MISE_GLOBAL_CONFIG_FILE

# shellcheck source=./.bootstrap/lib.sh
source ../lib.sh

# shellcheck source=./.bootstrap/debian/lib.sh
source lib.sh

# Sets MODULES, the modules to run in order, and the variables the modules read
# shellcheck source=/dev/null
source "profiles/$PROFILE.sh"

# MISE_SYSTEM_WIDE=1 in a profile installs the mise tools for all users. Without it they go in the user's home, as on macOS.
MISE_SYSTEM_WIDE="${MISE_SYSTEM_WIDE:-0}"
if [[ $MISE_SYSTEM_WIDE == 1 ]]; then
  export PATH="/usr/local/share/mise/shims:$PATH"
else
  export PATH="$USER_HOME/.local/share/mise/shims:$PATH"
fi

# INSTALL_CLAUDE=1 in a profile installs Claude Code for the user
INSTALL_CLAUDE="${INSTALL_CLAUDE:-0}"

# SETUP_GITEA=1 in a profile logs tea in to Gitea and uploads an SSH key
SETUP_GITEA="${SETUP_GITEA:-0}"

run_modules "${ARGS[@]}"
