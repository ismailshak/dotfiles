#!/usr/bin/env bash
#
# .bootstrap/debian/modules/secrets.sh - install age keys for sops

# has_age_key <home>: uses sudo because the login user may not be able to read the apps user's home
has_age_key() { sudo grep -qs '^AGE-SECRET-KEY-' "$1/.config/sops/age/keys.txt"; }

install_age_key() {
  local target_user="$1"
  local target_home
  target_home=$(getent passwd "$target_user" | cut -d: -f6)
  local dir="${target_home}/.config/sops/age"

  sudo mkdir -p "$dir"
  printf '%s\n' "$AGE_KEY" | sudo tee "${dir}/keys.txt" >/dev/null
  sudo chown -R "${target_user}:${target_user}" "${target_home}/.config/sops"
  sudo chmod 600 "${dir}/keys.txt"
}

run_secrets() {
  phase "Secrets"
  local AGE_KEY=""

  if ! has_age_key "$APPS_DIR" || ! has_age_key "$USER_HOME"; then
    until [[ $AGE_KEY == *AGE-SECRET-KEY-* ]]; do
      ask_multiline "Paste the age private key (from 1Password)" AGE_KEY
    done
  fi

  # The apps module creates this user too. The key has to be in its home before the stack starts.
  step "service user: $APPS_USER" id "$APPS_USER" -- create_apps_user
  step "age key for $APPS_USER" has_age_key "$APPS_DIR" -- install_age_key "$APPS_USER"
  step "age key for $USERNAME" has_age_key "$USER_HOME" -- install_age_key "$USERNAME"
  # apps.service runs sops, and systemd's PATH doesn't include mise's install dir
  step "sops → /usr/local/bin" mise_binary_linked sops -- link_mise_binary sops
  step "install apps-up.sh" cmp -s bin/apps-up.sh /usr/local/bin/apps-up.sh -- install_system_file bin/apps-up.sh /usr/local/bin/apps-up.sh 0755
}
