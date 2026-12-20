# Sourced from ~/.zshenv, so it runs for EVERY zsh (including non-interactive
# `zsh -c`). Keep it to cheap env/PATH setup only: no output,
# no `eval "$(tool init)"`, nothing terminal-specific (e.g. TERM).

# mise shims, so scripts run outside an interactive shell find mise tools
export PATH="$HOME/.local/share/mise/shims:$PATH"

# User-installed binaries. On Debian mise lives in /usr/local/bin, so mise activate doesn't add this directory.
export PATH="$HOME/.local/bin:$PATH"

# Without it, macOS tools that follow XDG keep their config in ~/Library/Application Support.
export XDG_CONFIG_HOME="$HOME/.config"

# Set default editor
export EDITOR="nvim"

# Use neovim as man pager
export MANPAGER="nvim +Man!"

# Add global tools OPAM switch to PATH (OCaml)
[ -d "$HOME/.opam/tools/bin" ] && export PATH="$PATH:$HOME/.opam/tools/bin"

# Add Cargo bin to PATH
[ -d "$HOME/.cargo/bin" ] && . "$HOME/.cargo/env"

# Open links in the Windows browser from WSL
[ -n "$WSL_DISTRO_NAME" ] && export BROWSER="$HOME/.zsh/bin/wsl-browser"
