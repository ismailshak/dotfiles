#!/usr/bin/env bash

is_cask() { brew list --cask "$1" &>/dev/null; }

# Succeeds when the cask's app is already in /Applications. brew install fails if the app was installed by hand.
is_manually_installed_app() {
  local app
  while IFS= read -r app; do
    [[ -d /Applications/$app ]] && return 0
  done < <(brew info --cask --json=v2 "$1" |
    jq -r '.casks[0].artifacts[] | (.app, .uninstall) | .. | strings | select(endswith(".app")) | split("/") | last')
  return 1
}

cask_present() { is_cask "$1" || is_manually_installed_app "$1"; }

run_apps() {
  phase "Apps"
  while read -r cask; do
    step "cask: $cask" cask_present "$cask" -- brew install --cask "$cask"
  done < <(grep -hvE '^[[:space:]]*(#|$)' "${CASK_MANIFESTS[@]}")

  step "fonts" false -- make -C "$CODE_DIR/dotfiles" sync_fonts
}
