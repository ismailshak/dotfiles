#!/usr/bin/env bash

CASK_MANIFEST="packages/casks.txt"

is_cask() { brew list --cask "$1" &>/dev/null; }

# True when the cask's app is in /Applications without Homebrew having installed it. brew install fails on those.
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
  done < <(grep -vE '^[[:space:]]*(#|$)' "$CASK_MANIFEST")

  step "fonts" false -- make -C "$CODE_DIR/dotfiles" sync_fonts
}
