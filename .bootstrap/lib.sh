#!/usr/bin/env bash

set -euo pipefail

LOG_FILE="${LOG_FILE:-/tmp/bootstrap-log.log}"
SPINNER="⣷⣯⣟⡿⢿⣻⣽⣾"

# stdout and stderr go to the log with a timestamp per line; fd 3 is the terminal
exec 3>&1
exec > >(while IFS= read -r line; do printf '[%s] %s\n' "$(date '+%H:%M:%S')" "$line"; done >>"$LOG_FILE") 2>&1

tty() { printf '%s' "$*" >&3; }
tty_ln() { printf '%s\n' "$*" >&3; }

c_green=$'\033[32m'
c_red=$'\033[31m'
c_grey=$'\033[90m'
c_yellow=$'\033[33m'
c_bold=$'\033[1m'
c_reset=$'\033[0m'

ok() { tty_ln "  ${c_green}✓${c_reset} $*"; }
skip() { tty_ln "  ${c_grey}•${c_reset} $* ${c_grey}(already done)${c_reset}"; }
fail() { tty_ln "  ${c_red}✗${c_reset} $*"; }
note() { tty_ln "    ${c_grey}$*${c_reset}"; }
warn() { tty_ln "  ${c_yellow}⚠${c_reset}  $*"; }

spin() {
  local label=$1
  echo "--- step: $label ($(date '+%H:%M:%S')) ---"

  shift
  (
    set -e
    "$@"
  ) &
  local pid=$! i=0 n=${#SPINNER}
  while kill -0 "$pid" 2>/dev/null; do
    i=$(((i + 1) % n))
    tty $'\r'"  ${SPINNER:i:1} ${label}…"
    sleep 0.1
  done
  wait "$pid"
}

phase() {
  tty_ln ""
  tty_ln "${c_bold}- $*${c_reset}"
}

# step <label> [guard...] -- <action...>: skipped when the guard succeeds, aborts with the log tail when the action fails
step() {
  local label=$1
  shift
  local -a guard=() action=()
  local into=guard
  while (($#)); do
    if [[ $1 == -- ]]; then
      into=action
      shift
      continue
    fi
    [[ $into == guard ]] && guard+=("$1") || action+=("$1")
    shift
  done

  # The guard runs under the spinner too, because some guards wait on the network
  if ((${#guard[@]})) && spin "$label" "${guard[@]}" &>/dev/null; then
    tty $'\r\033[0K'
    skip "$label"
    return 0
  fi

  local rc=0
  # bash ignores set -e inside `spin ... || rc=$?`, so the action would carry on after a failed command
  set +e
  spin "$label" "${action[@]}"
  rc=$?
  set -e
  tty $'\r\033[0K'
  if ((rc == 0)); then
    ok "$label"
  else
    fail "$label (exit $rc)"
    tail -n 8 "$LOG_FILE" >&3 2>/dev/null || true
    return "$rc"
  fi
}

# confirm <question> [Y|N]: returns 0 on yes; an empty answer takes the default.
# It reads /dev/tty because stdin is the pipe under `curl | sh`.
confirm() {
  local q=$1 default=${2:-N} reply
  tty "$q [$([[ $default == [Yy] ]] && echo Y/n || echo y/N)] "
  read -r reply </dev/tty
  reply=${reply:-$default}
  [[ $reply == [Yy] ]]
}

# ask [-s] <prompt> <var>: stores the answer in the named variable; -s masks the input
ask() {
  local secret=0
  [[ $1 == -s ]] && {
    secret=1
    shift
  }
  local prompt=$1 __var=$2 __val char
  tty "$prompt "
  if ((secret)); then
    __val=''
    while IFS= read -r -s -n1 char </dev/tty; do
      [[ -z $char ]] && break
      if [[ $char == $'\177' || $char == $'\b' ]]; then
        if ((${#__val} > 0)); then
          __val=${__val%?}
          tty $'\b \b'
        fi
      else
        __val+=$char
        tty '*'
      fi
    done
    tty_ln ""
  else read -r __val </dev/tty; fi
  printf -v "$__var" '%s' "$__val"
}

# ask_multiline <prompt> <var>: stores the answer in the named variable; an empty line ends the input
ask_multiline() {
  local __var=$2 __val='' line
  tty "$1 (press Enter twice to submit): "
  tty_ln ""
  while IFS= read -r line </dev/tty; do
    [[ -z $line ]] && break
    __val+="$line"$'\n'
  done
  printf -v "$__var" '%s' "${__val%$'\n'}"
}

# The name and email go in ~/.gitconfig_local because the dotfiles repo is public. .gitconfig includes that file.
git_identity_set() {
  [[ -n $(git config --file "$USER_HOME/.gitconfig_local" user.name 2>/dev/null) &&
  -n $(git config --file "$USER_HOME/.gitconfig_local" user.email 2>/dev/null) ]]
}

# ask_git_identity: prompts for GIT_NAME and GIT_EMAIL unless the identity is already set. An empty answer asks again.
ask_git_identity() {
  git_identity_set && return 0
  GIT_NAME="" GIT_EMAIL=""
  while [[ -z $GIT_NAME ]]; do ask "Git name:" GIT_NAME; done
  while [[ -z $GIT_EMAIL ]]; do ask "Git email:" GIT_EMAIL; done
}

set_git_identity() {
  git config --file "$USER_HOME/.gitconfig_local" user.name "$1" &&
    git config --file "$USER_HOME/.gitconfig_local" user.email "$2"
}

MACHINE_NAME=""

# GitHub and Gitea show this name beside the machine's SSH key
ask_machine_name() {
  [[ -n $MACHINE_NAME ]] && return 0
  ask "Name for this machine's SSH keys [$(hostname -s)]:" MACHINE_NAME
  MACHINE_NAME=${MACHINE_NAME:-$(hostname -s)}
}

mise_tools_installed() {
  local missing
  missing=$(mise ls --missing) && [[ -z $missing ]]
}

GH_SSH_KEY_PATH="$USER_HOME/.ssh/id_ed25519_github"

gh_ssh_key_added() {
  [[ -f $GH_SSH_KEY_PATH.pub ]] &&
    gh ssh-key list | grep -F "$(cut -d' ' -f2 "$GH_SSH_KEY_PATH.pub")" >/dev/null
}

setup_gh_ssh() {
  local ssh_config="$USER_HOME/.ssh/config"
  mkdir -p "$USER_HOME/.ssh"
  chmod 700 "$USER_HOME/.ssh"
  [[ -f $GH_SSH_KEY_PATH ]] || ssh-keygen -t ed25519 -f "$GH_SSH_KEY_PATH" -N "" -C "github@$MACHINE_NAME"
  if ! grep -q "Host github.com" "$ssh_config" 2>/dev/null; then
    printf '\nHost github.com\n  IdentityFile %s\n  AddKeysToAgent yes\n' "$GH_SSH_KEY_PATH" >>"$ssh_config"
    chmod 600 "$ssh_config"
  fi
  gh ssh-key add "$GH_SSH_KEY_PATH.pub" --title "$MACHINE_NAME"
}

gh_ssh_steps() {
  gh_ssh_key_added || ask_machine_name
  step "gh ssh" gh_ssh_key_added -- setup_gh_ssh
}

# sync_dots skips a file or folder that already exists, so the copy in the home folder can be out of date
warn_unlinked_dots() {
  local dots="$CODE_DIR/dotfiles" file
  while IFS= read -r file; do
    [[ -f $dots/$file ]] || continue
    cmp -s "$dots/$file" "$USER_HOME/$file" || warn "$USER_HOME/$file is missing or differs from the dotfiles repo"
  done < <(git -C "$dots" ls-files .zsh .config .gitconfig .tmux.conf .hushlogin)
}

CLAUDE_SETTINGS="$USER_HOME/.claude/settings.json"
# sync_dots links ~/.claude/statusline.sh to the copy in the dotfiles clone
CLAUDE_STATUSLINE_COMMAND="bash ~/.claude/statusline.sh"

# The native installer puts claude in ~/.local/bin and updates it in the background
install_claude() {
  curl -fsSL https://claude.ai/install.sh | bash
}

# ~/.zshenv holds machine-local entries such as tokens
CLAUDE_DENY_ZSHENV="Read(~/.zshenv)"

# edit_claude_settings <jq args...>: applies a jq filter to settings.json
edit_claude_settings() {
  mkdir -p "$(dirname "$CLAUDE_SETTINGS")"
  [[ -s $CLAUDE_SETTINGS ]] || echo '{}' >"$CLAUDE_SETTINGS"
  jq "$@" "$CLAUDE_SETTINGS" >"$CLAUDE_SETTINGS.tmp" &&
    mv "$CLAUDE_SETTINGS.tmp" "$CLAUDE_SETTINGS"
}

claude_statusline_set() {
  [[ $(jq -r '.statusLine.command // empty' "$CLAUDE_SETTINGS" 2>/dev/null) == "$CLAUDE_STATUSLINE_COMMAND" ]]
}

set_claude_statusline() {
  edit_claude_settings --arg cmd "$CLAUDE_STATUSLINE_COMMAND" '.statusLine = {type: "command", command: $cmd}'
}

claude_zshenv_denied() {
  jq -e --arg rule "$CLAUDE_DENY_ZSHENV" '.permissions.deny // [] | index($rule)' "$CLAUDE_SETTINGS" &>/dev/null
}

deny_claude_zshenv() {
  edit_claude_settings --arg rule "$CLAUDE_DENY_ZSHENV" '.permissions.deny = ((.permissions.deny // []) + [$rule] | unique)'
}

# Interactive shells set this too. Without it, macOS tools that follow XDG keep their config in ~/Library/Application Support.
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$USER_HOME/.config}"
TEA_CONFIG="$XDG_CONFIG_HOME/tea/config.yml"
GITEA_SSH_KEY_PATH="$USER_HOME/.ssh/id_ed25519_gitea"

# tea_login <field>: prints a field of the first tea login, or nothing when there isn't one
tea_login() { tea login list -o json 2>/dev/null | jq -r ".[0].$1 // empty"; }

# Prints "<host> <port>" from the first repo's SSH clone URL, because Gitea's API doesn't return its SSH host.
# Without a repo, it prints the web host and no port.
gitea_ssh_target() {
  local url host port=""
  url=$(tea api '/user/repos?limit=1' 2>/dev/null | jq -r '.[0].ssh_url // empty' 2>/dev/null)
  if [[ $url == ssh://* ]]; then
    url=${url#ssh://}
    url=${url#*@}
    url=${url%%/*}
    host=${url%%:*}
    [[ $url == *:* ]] && port=${url#*:}
  elif [[ -n $url ]]; then
    url=${url#*@}
    host=${url%%:*}
  else
    url=$(tea_login url)
    url=${url#*://}
    host=${url%%/*}
  fi
  printf '%s %s\n' "$host" "$port"
}

gitea_ssh_key_added() {
  [[ -f $GITEA_SSH_KEY_PATH.pub ]] &&
    tea ssh-keys ls -o json | grep -qF "$(ssh-keygen -lf "$GITEA_SSH_KEY_PATH.pub" | cut -d' ' -f2)"
}

setup_gitea_ssh() {
  local host port ssh_config="$USER_HOME/.ssh/config"
  read -r host port < <(gitea_ssh_target)
  mkdir -p "$USER_HOME/.ssh"
  chmod 700 "$USER_HOME/.ssh"
  [[ -f $GITEA_SSH_KEY_PATH ]] || ssh-keygen -t ed25519 -f "$GITEA_SSH_KEY_PATH" -N "" -C "gitea@$MACHINE_NAME"
  if ! grep -qx "Host $host" "$ssh_config" 2>/dev/null; then
    {
      printf '\nHost %s\n  User git\n  IdentityFile %s\n  AddKeysToAgent yes\n' "$host" "$GITEA_SSH_KEY_PATH"
      if [[ -n $port ]]; then printf '  Port %s\n' "$port"; fi
    } >>"$ssh_config"
    chmod 600 "$ssh_config"
  fi
  tea ssh-keys add --title "$MACHINE_NAME" "$GITEA_SSH_KEY_PATH.pub"
}

GITEA_SSH_PROXY="cloudflared access ssh --hostname %h"

# gitea_ssh_reachable [ssh options...]: succeeds when SSH can log in to Gitea
gitea_ssh_reachable() {
  local host port
  read -r host port < <(gitea_ssh_target)
  ssh -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new "$@" -T "git@$host" &>/dev/null
}

# Adds cloudflared to the SSH config for a Gitea host that only accepts SSH through Cloudflare Access
add_gitea_ssh_proxy() {
  local host port ssh_config="$USER_HOME/.ssh/config"
  read -r host port < <(gitea_ssh_target)
  if ! gitea_ssh_reachable -o ProxyCommand="$GITEA_SSH_PROXY"; then
    echo "Gitea SSH doesn't answer directly or through the proxy" >&2
    return 1
  fi
  awk -v host="Host $host" -v proxy="  ProxyCommand $GITEA_SSH_PROXY" '{ print } $0 == host { print proxy }' \
    "$ssh_config" >"$ssh_config.tmp" && mv "$ssh_config.tmp" "$ssh_config"
  chmod 600 "$ssh_config"
}

# tea matches an SSH remote to a login by ssh_host, but tea login add sets ssh_host to the web host.
tea_ssh_host_set() {
  local host port
  read -r host port < <(gitea_ssh_target)
  [[ $(tea_login ssh_host) == "$host" ]]
}

set_tea_ssh_host() {
  local host port
  read -r host port < <(gitea_ssh_target)
  NAME=$(tea_login name) HOST=$host KEY=$GITEA_SSH_KEY_PATH \
    yq -i '(.logins[] | select(.name == strenv(NAME))) |= (.ssh_host = strenv(HOST) | .ssh_key = strenv(KEY))' "$TEA_CONFIG"
}

# The Gitea domain is a prompt because this repo is public.
gitea_steps() {
  local GITEA_URL=""
  if [[ -z $(tea_login name) ]]; then
    ask "Gitea domain (blank to skip):" GITEA_URL
    [[ -n $GITEA_URL ]] || return 0
    note "if no browser opens, the Gitea login URL is in $LOG_FILE"
  fi
  step "gitea login" test -n "$(tea_login name)" -- tea login add --oauth --url "$GITEA_URL"
  gitea_ssh_key_added || ask_machine_name
  step "gitea ssh" gitea_ssh_key_added -- setup_gitea_ssh
  step "gitea ssh proxy" gitea_ssh_reachable -- add_gitea_ssh_proxy
  step "tea ssh host" tea_ssh_host_set -- set_tea_ssh_host
  # Without a default login, tea asks for confirmation in every repo it can't match to a login.
  step "tea default login" [ "$(tea_login default)" = true ] -- tea login default "$(tea_login name)"
}

usage_error() {
  local -a profiles=(profiles/*.sh)
  profiles=("${profiles[@]#profiles/}")
  profiles=("${profiles[@]%.sh}")

  tty_ln "$1"
  tty_ln "Usage: bootstrap.sh --<profile> [--only <module>]"
  tty_ln "Profiles: ${profiles[*]/#/--}"
  exit 1
}

# select_profile <args...>: sets PROFILE from the flag that names a file in profiles/, and ARGS to the other arguments.
# There is no default because the wrong profile would set the machine up as a different one.
select_profile() {
  local -a selected=()

  ARGS=()
  while (($#)); do
    if [[ $1 == --* && -f profiles/${1#--}.sh ]]; then
      selected+=("${1#--}")
    else
      ARGS+=("$1")
    fi
    shift
  done

  if ((${#selected[@]} != 1)); then
    # The error names the first unknown argument. --only and its module are valid, so the loop skips them.
    local i message="Pass exactly one profile flag."
    for ((i = 0; i < ${#ARGS[@]}; i++)); do
      if [[ ${ARGS[i]} == --only ]]; then
        i=$((i + 1))
      else
        message="Unknown argument '${ARGS[i]}'. $message"
        break
      fi
    done
    usage_error "$message"
  fi
  # shellcheck disable=SC2034
  PROFILE=${selected[0]}
}

declare -a _CLEANUP_DIRS=()
SUDO_KEEPALIVE_PID=""

cleanup() {
  local code=$?
  [[ -n $SUDO_KEEPALIVE_PID ]] && kill "$SUDO_KEEPALIVE_PID" 2>/dev/null || true
  ((${#_CLEANUP_DIRS[@]})) && rm -rf "${_CLEANUP_DIRS[@]}"
  tput cnorm 2>/dev/null || true
  exit "$code"
}

trap cleanup EXIT
trap 'exit 130' INT TERM # Ctrl-C exits 130, which then fires EXIT

keep_sudo_warm() {
  (while true; do
    sudo -n true
    sleep 50
  done) &
  SUDO_KEEPALIVE_PID=$!
}

mktempd() {
  local d
  d=$(mktemp -d)
  _CLEANUP_DIRS+=("$d")
  printf '%s' "$d"
}

install_system_file() {
  sudo install -D -m "${3:-0644}" "$1" "$2"
}

# run_modules [--only <module>]: runs preflight, then every module in MODULES or just the named one.
# A module is modules/<name>.sh in the current directory and defines run_<name>.
run_modules() {
  local only="" m
  if (($#)); then
    [[ $1 == --only ]] || usage_error "Unknown argument '$1'."
    (($# >= 2)) || usage_error "--only needs a module. Modules: ${MODULES[*]}"
    (($# == 2)) || usage_error "Unknown argument '$3'."
    only=$2
    # A name with a space could match two neighbours in the list and run neither
    [[ $only != *" "* && " ${MODULES[*]} " == *" $only "* ]] || usage_error "Unknown module '$only'. Modules: ${MODULES[*]}"
  fi

  for m in preflight "${MODULES[@]}"; do
    [[ -n $only && $m != preflight && $m != "$only" ]] && continue
    # shellcheck source=/dev/null
    source "modules/${m}.sh"
    "run_${m}"
  done

  tty_ln ""
  tty_ln "${c_green}All done 🚀${c_reset}  ${c_grey}log: $LOG_FILE${c_reset}"
}
