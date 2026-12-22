#!/usr/bin/env bash
#
# .bootstrap/debian/modules/devtools.sh - mise and its tools, Docker, gh and the GitHub SSH key, the dotfiles clone, terminfo and Claude Code.

install_docker() {
  sudo install -m 0755 -d /etc/apt/keyrings
  sudo curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
  sudo chmod a+r /etc/apt/keyrings/docker.asc

  sudo tee /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/debian
Suites: $(. /etc/os-release && echo "$VERSION_CODENAME")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF

  sudo apt update
  sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
}

DOCKER_DAEMON_JSON="/etc/docker/daemon.json"

install_docker_daemon_config() {
  install_system_file config/docker/daemon.json "$DOCKER_DAEMON_JSON"
  sudo systemctl restart docker
}

GH_SSH_KEY_PATH="$USER_HOME/.ssh/id_ed25519_github"
setup_gh_ssh() {
  ssh-keygen -t ed25519 -f "$GH_SSH_KEY_PATH" -N "" -C "github@$(hostname)"

  local ssh_config="$USER_HOME/.ssh/config"
  mkdir -p "$USER_HOME/.ssh"
  chmod 700 "$USER_HOME/.ssh"
  if ! grep -q "Host github.com" "$ssh_config" 2>/dev/null; then
    tee -a "$ssh_config" >/dev/null <<EOF

Host github.com
  IdentityFile $GH_SSH_KEY_PATH
  AddKeysToAgent yes
EOF
    chmod 600 "$ssh_config"
  fi

  gh ssh-key add "$GH_SSH_KEY_PATH.pub" --title "$(hostname)"
}

install_mise() {
  local install_script
  install_script="/tmp/install.sh"

  # Download and verify the mise install script signature
  gpg --keyserver hkps://keys.openpgp.org --recv-keys 24853EC9F655CE80B48E6C3A8B81C9D17413A06D
  curl https://mise.jdx.dev/install.sh.sig | gpg --decrypt >"$install_script"

  # sudo is needed because the install script `mv`s the binary to /usr/local/bin
  sudo MISE_INSTALL_PATH="/usr/local/bin/mise" sh "$install_script"
}

MISE_SYSTEM_CONFIG="/etc/mise/config.toml"

# With MISE_SYSTEM_WIDE=1, installs every tool in the mise config into root-owned /usr/local/share/mise, for all users.
# MISE_GLOBAL_CONFIG_FILE is passed because sudo drops it. root has no other mise config until $MISE_SYSTEM_CONFIG is linked.
# Otherwise it is a plain `mise install` into the user's home, and sync_dots links the config.
install_mise_tools() {
  if [[ $MISE_SYSTEM_WIDE == 1 ]]; then
    sudo mise trust "$MISE_GLOBAL_CONFIG_FILE" &&
      sudo MISE_GLOBAL_CONFIG_FILE="$MISE_GLOBAL_CONFIG_FILE" MISE_YES=1 mise install --system &&
      sudo MISE_GLOBAL_CONFIG_FILE="$MISE_GLOBAL_CONFIG_FILE" mise reshim --system
  else
    mise install
  fi
}

# $MISE_SYSTEM_CONFIG is the mise config root reads. `sudo mise upgrade` outside the bootstrap depends on it.
link_mise_system_config() {
  sudo mkdir -p "$(dirname "$MISE_SYSTEM_CONFIG")" &&
    sudo ln -sfn "$CODE_DIR/dotfiles/.config/mise/config.toml" "$MISE_SYSTEM_CONFIG" &&
    sudo mise trust "$MISE_SYSTEM_CONFIG"
}

clone_dotfiles() {
  env GIT_SSH_COMMAND="ssh -o StrictHostKeyChecking=no" gh repo clone "$DOTFILES_REPO" "$CODE_DIR/dotfiles"
}

install_wezterm_terminfo() {
  local tmp tempfile
  tmp=$(mktempd)
  tempfile="$tmp/terminfo"
  curl -o "$tempfile" https://raw.githubusercontent.com/wezterm/wezterm/main/termwiz/data/wezterm.terminfo &&
    chmod a+r "$tempfile" &&
    sudo tic -x -o /etc/terminfo "$tempfile"
}

run_devtools() {
  phase "Dev tools"
  local GIT_NAME="" GIT_EMAIL=""
  step "mise" command -v mise -- install_mise
  step "mise tools" [ -z "$(mise ls --missing)" ] -- install_mise_tools
  step "docker" command -v docker -- install_docker
  step "docker daemon config" cmp -s config/docker/daemon.json "$DOCKER_DAEMON_JSON" -- install_docker_daemon_config
  note "check $LOG_FILE for the gh auth one-time code"
  step "gh auth" gh auth status -- gh auth login --skip-ssh-key --git-protocol ssh --web --scopes "admin:public_key"
  step "gh ssh" test -f "$GH_SSH_KEY_PATH" -- setup_gh_ssh
  ask_git_identity
  step "git identity" git_identity_set -- set_git_identity "$GIT_NAME" "$GIT_EMAIL"
  if [[ $SETUP_GITEA == 1 ]]; then gitea_steps; fi
  step "dotfiles" test -d "$CODE_DIR/dotfiles" -- clone_dotfiles
  if [[ $INSTALL_CLAUDE == 1 ]]; then
    step "claude code" test -x "$USER_HOME/.local/bin/claude" -- install_claude
    step "claude statusline" claude_statusline_set -- set_claude_statusline
    step "claude deny ~/.zshenv" claude_zshenv_denied -- deny_claude_zshenv
  fi
  step "dotfiles sync" false -- make -C "$CODE_DIR/dotfiles" sync_dots
  if [[ $MISE_SYSTEM_WIDE == 1 ]]; then
    step "mise system config" [ "$(readlink "$MISE_SYSTEM_CONFIG")" = "$CODE_DIR/dotfiles/.config/mise/config.toml" ] -- link_mise_system_config
  else
    step "mise trust" false -- mise trust "$HOME/.config/mise/config.toml"
  fi
  step "wezterm terminfo" infocmp -x wezterm -- install_wezterm_terminfo
}
