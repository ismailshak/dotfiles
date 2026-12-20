#!/usr/bin/env bash
#
# .bootstrap/debian/modules/preflight.sh - check for prerequisites before running the bootstrap (and keep sudo alive for background processes)

run_preflight() {
  # wipe LOG_FILE on each run, but keep the file itself so we can tail it later
  : >"$LOG_FILE"

  # # Switch to global sudo timestamp so backgrounded processes (spin) can use cached creds
  # echo 'Defaults timestamp_type=global' | sudo tee /etc/sudoers.d/bootstrap-timestamp >/dev/null

  sudo -v # prompt interactively before any output
  phase "Preflight"
  note "profile $PROFILE on $(hostname)"
  step "debian" test -f /etc/debian_version -- false
  # --wsl configures WSL itself, and anything else would build a server in a distro behind Windows Firewall
  case "$PROFILE" in
  wsl) step "inside WSL (--wsl needs it)" test -n "${WSL_DISTRO_NAME:-}" -- false ;;
  atlas) step "not inside WSL (--atlas is for a real machine)" test -z "${WSL_DISTRO_NAME:-}" -- false ;;
  esac
  # bash's /dev/tcp instead of nc, which a fresh Debian install may not have
  step "internet" timeout 3 bash -c ': </dev/tcp/deb.debian.org/443' -- false
  keep_sudo_warm
}
