#!/usr/bin/env bash
#
# .bootstrap/modules/repos.sh - clone my GitHub repos and set up neovim. Shared by macOS and Debian.
#
# (depends on gh auth)

clone_repo() {
  env GIT_SSH_COMMAND="ssh -o StrictHostKeyChecking=no" gh repo clone "$1" "$CODE_DIR/${1#*/}"
}

link_nvim_config() {
  mkdir -p "$USER_HOME/.config"
  ln -s "$CODE_DIR/nvim" "$USER_HOME/.config/nvim"
}

run_repos() {
  phase "GitHub repos → $CODE_DIR"
  # gh repo list stops at 30 repos unless it gets a limit
  local repos
  if repos=$(gh repo list --no-archived --limit 1000 --json nameWithOwner --jq '.[].nameWithOwner'); then
    while read -r repo; do
      [[ -n $repo ]] || continue
      step "clone: ${repo#*/}" test -d "$CODE_DIR/${repo#*/}" -- clone_repo "$repo"
    done <<<"$repos"
  else
    warn "Couldn't list the GitHub repos, so none were cloned. Rerun with --only repos."
  fi

  if [[ ! -d $CODE_DIR/nvim ]]; then
    warn "Skipped the neovim setup because $CODE_DIR/nvim is missing"
    return 0
  fi
  step "neovim config" test -e "$USER_HOME/.config/nvim" -- link_nvim_config
  step "neovim plugins" false -- nvim --headless "+Lazy! restore" "+MasonToolsInstallSync" +qa
}
