#!/usr/bin/env bash

# One setting per line: host, domain, key, type, value. Host "current" writes to this Mac's own preferences with -currentHost.

# KeyRepeat 2 and InitialKeyRepeat 15 are the fastest the UI allows.
# Tap to click has four keys: one for each trackpad type, one global and one for this Mac only.
GENERAL_SETTINGS="
any NSGlobalDomain NSAutomaticCapitalizationEnabled bool false
any NSGlobalDomain NSAutomaticSpellingCorrectionEnabled bool false
any NSGlobalDomain KeyRepeat int 2
any NSGlobalDomain InitialKeyRepeat int 15
any com.apple.AppleMultitouchTrackpad Clicking bool true
any com.apple.driver.AppleBluetoothMultitouch.trackpad Clicking bool true
any NSGlobalDomain com.apple.mouse.tapBehavior int 1
current NSGlobalDomain com.apple.mouse.tapBehavior int 1
"

FINDER_SETTINGS="
any com.apple.finder FXRemoveOldTrashItems bool true
any com.apple.finder FXEnableExtensionChangeWarning bool false
"

DOCK_SETTINGS="
any com.apple.dock autohide bool true
any com.apple.dock tilesize int 30
"

# host_defaults <host> <defaults args...>
host_defaults() {
  local host=$1
  shift
  if [[ $host == current ]]; then defaults -currentHost "$@"; else defaults "$@"; fi
}

settings_current() {
  local host domain key type value
  while read -r host domain key type value; do
    [[ -n $host ]] || continue
    # defaults read prints a bool as 1 or 0
    case "$value" in true) value=1 ;; false) value=0 ;; esac
    [[ $(host_defaults "$host" read "$domain" "$key" 2>/dev/null) == "$value" ]] || return 1
  done <<<"$1"
}

# write_settings <settings> [app]: restarts the app after writing, because Finder and the Dock read their settings at launch
write_settings() {
  local host domain key type value
  while read -r host domain key type value; do
    [[ -n $host ]] || continue
    host_defaults "$host" write "$domain" "$key" "-$type" "$value"
  done <<<"$1"
  [[ -z ${2:-} ]] || killall "$2" || true
}

run_settings() {
  phase "macOS Settings"
  settings_current "$GENERAL_SETTINGS" || note "log out and back in to apply the keyboard and trackpad settings"
  step "general" settings_current "$GENERAL_SETTINGS" -- write_settings "$GENERAL_SETTINGS"
  step "finder" settings_current "$FINDER_SETTINGS" -- write_settings "$FINDER_SETTINGS" Finder
  step "dock" settings_current "$DOCK_SETTINGS" -- write_settings "$DOCK_SETTINGS" Dock
}
