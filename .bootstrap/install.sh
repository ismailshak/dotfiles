#!/usr/bin/env sh
#
# Clones this repo to /tmp/dotfiles and runs the bootstrap for the current OS.
#
# macOS:  curl -fsSL https://raw.githubusercontent.com/ismailshak/dotfiles/main/.bootstrap/install.sh | sh -s -- --personal
# Debian: wget -qO- https://raw.githubusercontent.com/ismailshak/dotfiles/main/.bootstrap/install.sh | sh -s -- --wsl

set -e

REPO_URL="https://github.com/ismailshak/dotfiles.git"
DEST="/tmp/dotfiles"

# Homebrew doesn't install as root, and the Debian bootstrap sets up the user who runs it.
if [ "$(id -u)" -eq 0 ]; then
  echo "Do not run as root or with sudo"
  exit 1
fi

case "$(uname -s)" in
Darwin)
  platform=macos
  # git comes with the Xcode Command Line Tools.
  if ! xcode-select -p >/dev/null 2>&1; then
    xcode-select --install
    echo "Finish the Xcode Command Line Tools install, then run this script again"
    exit 1
  fi
  ;;
Linux)
  if [ ! -f /etc/debian_version ]; then
    echo "Unsupported Linux distribution: only Debian has a bootstrap"
    exit 1
  fi
  platform=debian
  if ! command -v git >/dev/null 2>&1; then
    sudo apt-get update -qq && sudo apt-get install -y git
  fi
  ;;
*)
  echo "Unsupported OS: $(uname -s)"
  exit 1
  ;;
esac

if [ -d "$DEST/.git" ]; then
  git -C "$DEST" pull --ff-only
else
  git clone "$REPO_URL" "$DEST"
fi

bash "$DEST/.bootstrap/$platform/bootstrap.sh" "$@"
