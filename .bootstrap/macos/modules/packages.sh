#!/usr/bin/env bash

FORMULA_MANIFEST="packages/formulas.txt"
BREW="/opt/homebrew/bin/brew"
# shellcheck disable=SC2016
BREW_SHELLENV='eval "$(/opt/homebrew/bin/brew shellenv)"'

is_formula() { brew list --formula "$1" &>/dev/null; }

install_homebrew() {
  local script
  script=$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
  NONINTERACTIVE=1 /bin/bash -c "$script"
}

add_brew_shellenv() {
  echo "$BREW_SHELLENV" >>"$USER_HOME/.zprofile"
}

install_mise() {
  curl -fsSL https://mise.run | sh
}

clone_dotfiles() {
  env GIT_SSH_COMMAND="ssh -o StrictHostKeyChecking=no" gh repo clone "$DOTFILES_REPO" "$CODE_DIR/dotfiles"
}

install_wezterm_terminfo() {
  local tmp
  tmp=$(mktempd)
  curl -fsSL https://raw.githubusercontent.com/wezterm/wezterm/main/termwiz/data/wezterm.terminfo -o "$tmp/terminfo"
  tic -x -o "$USER_HOME/.terminfo" "$tmp/terminfo"
}

run_packages() {
  phase "Packages & Tools"
  local GIT_NAME="" GIT_EMAIL=""
  step "homebrew" test -x "$BREW" -- install_homebrew
  step "homebrew shellenv" grep -qsxF "$BREW_SHELLENV" "$USER_HOME/.zprofile" -- add_brew_shellenv
  eval "$("$BREW" shellenv)"

  while read -r pkg; do
    step "brew: $pkg" is_formula "$pkg" -- brew install "$pkg"
  done < <(grep -vE '^[[:space:]]*(#|$)' "$FORMULA_MANIFEST")

  step "mise" command -v mise -- install_mise
  step "mise tools" mise_tools_installed -- mise install
  gh auth status &>/dev/null || note "check $LOG_FILE for the gh auth one-time code"
  step "gh auth" gh auth status -- gh auth login --skip-ssh-key --git-protocol ssh --web --scopes "admin:public_key"
  gh_ssh_steps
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
  warn_unlinked_dots
  step "mise trust" false -- mise trust "$HOME/.config/mise/config.toml"
  step "wezterm terminfo" infocmp -x wezterm -- install_wezterm_terminfo
}
