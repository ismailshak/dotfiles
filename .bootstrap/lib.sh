#!/usr/bin/env bash

set -euo pipefail

LOG_FILE="${LOG_FILE:-/tmp/bootstrap-log.log}"
SPINNER="⣷⣯⣟⡿⢿⣻⣽⣾"

# -- Output --

# stdout and stderr go to the log with a timestamp per line; fd 3 is the terminal
exec 3>&1
exec > >(while IFS= read -r line; do printf '[%s] %s\n' "$(date '+%H:%M:%S')" "$line"; done >>"$LOG_FILE") 2>&1

tty() { printf '%s' "$*" >&3; }
tty_ln() { printf '%s\n' "$*" >&3; }

# -- Rendering --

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
  "$@" &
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

  if ((${#guard[@]})) && "${guard[@]}" &>/dev/null; then
    skip "$label"
    return 0
  fi

  local rc=0
  spin "$label" "${action[@]}" || rc=$?
  tty $'\r\033[0K'
  if ((rc == 0)); then
    ok "$label"
  else
    fail "$label (exit $rc)"
    tail -n 8 "$LOG_FILE" >&3 2>/dev/null || true
    return "$rc"
  fi
}

# -- User input --

# confirm <question> [Y|N]: returns 0 on yes; an empty answer takes the default.
# Reads /dev/tty like ask does, because under `curl | sh` stdin is the pipe.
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

# -- Git identity --

# The identity goes in ~/.gitconfig_local, which .gitconfig includes, so the dotfiles carry none.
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

# -- Claude Code --

CLAUDE_SETTINGS="$USER_HOME/.claude/settings.json"
# sync_dots links ~/.claude/statusline.sh to the copy in the dotfiles clone
CLAUDE_STATUSLINE_COMMAND="bash ~/.claude/statusline.sh"

# The native installer puts claude in ~/.local/bin and updates it in the background
install_claude() {
  curl -fsSL https://claude.ai/install.sh | bash
}

claude_statusline_set() {
  [[ $(jq -r '.statusLine.command // empty' "$CLAUDE_SETTINGS" 2>/dev/null) == "$CLAUDE_STATUSLINE_COMMAND" ]]
}

# jq sets only statusLine, so the rest of settings.json stays
set_claude_statusline() {
  mkdir -p "$(dirname "$CLAUDE_SETTINGS")"
  [[ -s $CLAUDE_SETTINGS ]] || echo '{}' >"$CLAUDE_SETTINGS"
  jq --arg cmd "$CLAUDE_STATUSLINE_COMMAND" '.statusLine = {type: "command", command: $cmd}' "$CLAUDE_SETTINGS" >"$CLAUDE_SETTINGS.tmp" &&
    mv "$CLAUDE_SETTINGS.tmp" "$CLAUDE_SETTINGS"
}

# -- Cleanup --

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
  SUDO_KEEPALIVE_PID=$! # cleanup() reaps this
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

# -- Modules --

# run_modules [--only <module>]: runs preflight, then each module named in MODULES in order.
# --only always runs preflight before running the provided module.
# A module is modules/<name>.sh in the current directory and defines run_<name>.
run_modules() {
  local only="" m
  if [[ ${1:-} == --only ]]; then
    only=${2:-}
    if [[ " ${MODULES[*]} " != *" $only "* ]]; then
      echo "Unknown module '$only'. Modules: ${MODULES[*]}" >&3
      return 1
    fi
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
