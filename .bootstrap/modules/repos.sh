#!/usr/bin/env bash
#
# .bootstrap/modules/repos.sh - clone the neovim config and my active GitHub repos, then set up neovim
#
# gh has to be logged in first.

NVIM_REPO="ismailshak/nvim"
# Repos that haven't been pushed to in this many days aren't cloned.
ACTIVE_REPO_DAYS=365

clone_repo() {
  env GIT_SSH_COMMAND="ssh -o StrictHostKeyChecking=no" gh repo clone "$1" "$CODE_DIR/${1#*/}"
}

clone_step() {
  step "clone: ${1#*/}" test -d "$CODE_DIR/${1#*/}" -- clone_repo "$1"
}

link_nvim_config() {
  mkdir -p "$USER_HOME/.config"
  ln -s "$CODE_DIR/nvim" "$USER_HOME/.config/nvim"
}

run_repos() {
  phase "GitHub repos → $CODE_DIR"
  # Cloned separately so neovim still gets set up when the listing fails or the filter leaves this repo out.
  clone_step "$NVIM_REPO"

  if [[ $CLONE_ACTIVE_REPOS == 1 ]]; then
    # gh repo list returns 30 repos by default. --source leaves out forks.
    # jq computes the cutoff because date's options differ between macOS and Linux.
    local repos
    if repos=$(gh repo list --source --no-archived --limit 1000 --json nameWithOwner,pushedAt \
      --jq ".[] | select((.pushedAt | fromdateiso8601) > now - $ACTIVE_REPO_DAYS * 86400) | .nameWithOwner"); then
      while read -r repo; do
        [[ -n $repo && $repo != "$NVIM_REPO" ]] || continue
        clone_step "$repo"
      done <<<"$repos"
    else
      warn "Couldn't list the GitHub repos, so only the neovim config was cloned. Rerun with --only repos."
    fi
  fi

  if [[ ! -d $CODE_DIR/nvim ]]; then
    warn "Skipped the neovim setup because $CODE_DIR/nvim is missing"
    return 0
  fi
  step "neovim config" test -e "$USER_HOME/.config/nvim" -- link_nvim_config
  step "neovim plugins" false -- nvim --headless "+Lazy! restore" "+MasonToolsInstallSync" +qa
}
