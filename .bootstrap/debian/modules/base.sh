#!/usr/bin/env bash
#
# .bootstrap/debian/modules/base.sh - apt packages, single binaries from GitHub releases, and unattended upgrades. Every profile runs it.

APT_MANIFEST="packages/apt.txt"
GH_MANIFEST="packages/github.tsv"
AUTO_UPGRADES="/etc/apt/apt.conf.d/20auto-upgrades"

is_apt() { dpkg -s "$1" &>/dev/null; }

run_base() {
  phase "Base packages"
  step "apt update" false -- sudo apt-get update -y

  _raw_arch=$(uname -m)
  case "$_raw_arch" in
  x86_64) ARCH_GNU="x86_64" ARCH_GO="amd64" ARCH_MUSL="x86_64" ARCH_DEB="amd64" ARCH_MIXED="x86_64" ;;
  aarch64) ARCH_GNU="aarch64" ARCH_GO="arm64" ARCH_MUSL="aarch64" ARCH_DEB="arm64" ARCH_MIXED="arm64" ;;
  *)
    echo "Unsupported architecture: $_raw_arch"
    exit 1
    ;;
  esac

  # apt manifest: one package per line, comments start with #
  while read -r pkg; do

    step "apt: $pkg" is_apt "$pkg" -- sudo apt-get install -y "$pkg"
  done < <(grep -vE '^\s*(#|$)' "$APT_MANIFEST")

  # github manifest: name <TAB> repo <TAB> asset <TAB> binary
  while read -r name repo asset binary; do
    # substitute arch placeholders in the asset pattern
    asset="${asset//\{arch.gnu\}/$ARCH_GNU}"
    asset="${asset//\{arch.go\}/$ARCH_GO}"
    asset="${asset//\{arch.musl\}/$ARCH_MUSL}"
    asset="${asset//\{arch.deb\}/$ARCH_DEB}"
    asset="${asset//\{arch.mixed\}/$ARCH_MIXED}"
    step "github: $name" command -v "$binary" -- install_from_github "$repo" "$asset" "$binary"
  done < <(grep -vE '^\s*(#|$)' "$GH_MANIFEST")

  # Turns on the daily apt update and unattended-upgrade run. The health module installs atlas's policy for it.
  step "auto-upgrades" cmp -s config/apt/20auto-upgrades "$AUTO_UPGRADES" -- install_system_file config/apt/20auto-upgrades "$AUTO_UPGRADES"
}
