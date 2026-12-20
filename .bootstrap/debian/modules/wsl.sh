#!/usr/bin/env bash
#
# .bootstrap/debian/modules/wsl.sh - the WSL-only setup: /etc/wsl.conf, systemd as PID 1 and the Windows programs the distro uses.
#
# Runs before base, so it installs curl and unzip itself. It needs git for wsl.conf and does not install it: install.sh provides it.

WSL_CONF="/etc/wsl.conf"
WIN32YANK_ASSET="win32yank-x64.zip"
VSCODE_LINK="/usr/local/bin/code"
WSL_BROWSER="$REPO_DIR/.zsh/bin/wsl-browser"
XDG_OPEN="/usr/local/bin/xdg-open"

# git config reads and writes wsl.conf key by key, so the image's own [boot] section and a [user] section stay
wsl_conf_value() { git config --file "$WSL_CONF" --type=bool --get "$1" 2>/dev/null; }

wsl_conf_ready() {
  [[ $(wsl_conf_value boot.systemd) == true && $(wsl_conf_value interop.appendWindowsPath) == false ]]
}

write_wsl_conf() {
  sudo git config --file "$WSL_CONF" boot.systemd true &&
    sudo git config --file "$WSL_CONF" interop.appendWindowsPath false
}

install_curl_unzip() {
  sudo apt-get update -y && sudo apt-get install -y curl unzip
}

systemd_is_pid1() { [[ $(ps -p 1 -o comm=) == systemd ]]; }

windows_path_appended() { [[ :$PATH: == *:/mnt/c/* ]]; }

# cmd.exe runs from /mnt/c because it can't start in a \\wsl.localhost directory
vscode_launcher() {
  local profile
  profile=$(cd /mnt/c && /mnt/c/Windows/System32/cmd.exe /c 'echo %USERPROFILE%' | tr -d '\r')
  printf '%s/AppData/Local/Programs/Microsoft VS Code/bin/code' "$(wslpath "$profile")"
}

link_vscode() {
  local launcher
  launcher=$(vscode_launcher)
  test -x "$launcher" || {
    echo "$launcher is missing: run .bootstrap/windows/bootstrap.ps1 on Windows to install VS Code"
    return 1
  }
  sudo ln -sfn "$launcher" "$VSCODE_LINK"
}

vscode_linked() { [[ $(readlink "$VSCODE_LINK") == "$(vscode_launcher)" ]]; }

run_wsl() {
  phase "WSL"
  local conf_changed=0
  wsl_conf_ready || conf_changed=1
  step "wsl.conf" wsl_conf_ready -- write_wsl_conf

  # wsl.conf and %USERPROFILE%\.wslconfig are read when the distro starts, so a change applies only after a restart.
  # The PATH check catches a restart that never happened, even though wsl.conf is already right.
  if ((conf_changed)) || ! systemd_is_pid1 || windows_path_appended; then
    warn "Restart the distro to apply wsl.conf: run 'wsl --shutdown' in PowerShell, open Debian again and rerun this command."
    exit 1
  fi
  skip "distro restarted with wsl.conf"

  step "apt: curl unzip" dpkg -s curl unzip -- install_curl_unzip
  # Neovim uses it for the system clipboard when it is on the PATH
  step "win32yank.exe" command -v win32yank.exe -- install_from_github equalsraf/win32yank "$WIN32YANK_ASSET" win32yank.exe
  # appendWindowsPath=false keeps Windows programs off the PATH, so code is linked in by hand
  step "code → VS Code on Windows" vscode_linked -- link_vscode
  # The distro doesn't ship xdg-open. Tools call it to open links in a browser.
  step "xdg-open → Windows browser" cmp -s "$WSL_BROWSER" "$XDG_OPEN" -- install_system_file "$WSL_BROWSER" "$XDG_OPEN" 0755
}
