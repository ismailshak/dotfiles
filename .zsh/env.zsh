# Sourced from ~/.zshenv, so it runs for EVERY zsh (including non-interactive
# `zsh -c` from skhd/launchd). Keep it to cheap env/PATH setup only: no output,
# no `eval "$(tool init)"`, nothing terminal-specific (e.g. TERM).

# mise shims, so tools like jq resolve in yabai/skhd scripts
export PATH="$HOME/.local/share/mise/shims:$PATH"

# User-installed binaries like claude. On Debian mise is not in here, so mise activate does not add it.
export PATH="$HOME/.local/bin:$PATH"

# Set default editor
export EDITOR="nvim"

# Use neovim as man pager
export MANPAGER="nvim +Man!"

# Add global tools OPAM switch to PATH (OCaml)
[ -d "$HOME/.opam/tools/bin" ] && export PATH="$PATH:$HOME/.opam/tools/bin"

# Add Cargo bin to PATH
[ -d "$HOME/.cargo/bin" ] && . "$HOME/.cargo/env"

# Open links in the Windows browser from WSL (gh --web, fzf ctrl-o)
[ -n "$WSL_DISTRO_NAME" ] && export BROWSER="$HOME/.zsh/bin/wsl-browser"
