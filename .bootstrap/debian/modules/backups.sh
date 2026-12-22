#!/usr/bin/env bash
#
# .bootstrap/debian/modules/backups.sh - set up snapshots and remote back ups
#
# (depends on Docker [devtools.sh] and the age key [secrets.sh])

RESTIC_ENV_FILE="/etc/restic/env"

# True when every variable in the env file has a value
restic_env_set() {
  local name
  for name in RESTIC_REPOSITORY RESTIC_PASSWORD AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY HC_URL; do
    sudo grep -qsE "^$name=\"?[^\"]" "$RESTIC_ENV_FILE" || return 1
  done
}

configure_restic_env() {
  sudo mkdir -p /etc/restic
  sudo chmod 700 /etc/restic

  RESTIC_REPOSITORY="$1"
  RESTIC_PASSWORD="$2"
  BACKBLAZE_KEY_ID="$3"
  BACKBLAZE_APP_KEY="$4"
  HC_URL="$5"

  sudo tee "$RESTIC_ENV_FILE" >/dev/null <<EOF
RESTIC_REPOSITORY="$RESTIC_REPOSITORY"
RESTIC_PASSWORD="$RESTIC_PASSWORD"
AWS_ACCESS_KEY_ID="$BACKBLAZE_KEY_ID"
AWS_SECRET_ACCESS_KEY="$BACKBLAZE_APP_KEY"
HC_URL="$HC_URL"
EOF

  sudo chmod 600 "$RESTIC_ENV_FILE"
}

install_backup_unit() {
  install_system_file config/systemd/restic-backup.service /etc/systemd/system/restic-backup.service
  install_system_file config/systemd/restic-backup.timer /etc/systemd/system/restic-backup.timer
  sudo systemctl daemon-reload
  sudo systemctl enable --now restic-backup.timer
}

backup_unit_current() {
  cmp -s config/systemd/restic-backup.service /etc/systemd/system/restic-backup.service &&
    cmp -s config/systemd/restic-backup.timer /etc/systemd/system/restic-backup.timer &&
    systemctl is-enabled --quiet restic-backup.timer
}

run_backups() {
  phase "Snapshots & Backups"

  local RESTIC_REPOSITORY="" RESTIC_PASSWORD="" BACKBLAZE_KEY_ID="" BACKBLAZE_APP_KEY="" HC_URL=""

  if ! restic_env_set; then
    while [[ -z $RESTIC_REPOSITORY ]]; do ask "Restic repository:" RESTIC_REPOSITORY; done
    while [[ -z $RESTIC_PASSWORD ]]; do ask -s "Restic password:" RESTIC_PASSWORD; done
    while [[ -z $BACKBLAZE_KEY_ID ]]; do ask -s "Backblaze key ID:" BACKBLAZE_KEY_ID; done
    while [[ -z $BACKBLAZE_APP_KEY ]]; do ask -s "Backblaze app key:" BACKBLAZE_APP_KEY; done
    while [[ -z $HC_URL ]]; do ask -s "Healthcheck URL:" HC_URL; done
  fi

  # restic-backup.service runs restic, and systemd's PATH doesn't include mise's install dir
  step "restic → /usr/local/bin" mise_binary_linked restic -- link_mise_binary restic
  step "restic env file" restic_env_set -- configure_restic_env "$RESTIC_REPOSITORY" "$RESTIC_PASSWORD" "$BACKBLAZE_KEY_ID" "$BACKBLAZE_APP_KEY" "$HC_URL"
  step "install backup-server.sh" cmp -s bin/backup-server.sh /usr/local/bin/backup-server.sh -- install_system_file bin/backup-server.sh /usr/local/bin/backup-server.sh 755
  step "restic-backup.service" backup_unit_current -- install_backup_unit
  step "install restore-server.sh" cmp -s bin/restore-server.sh /usr/local/bin/restore-server.sh -- install_system_file bin/restore-server.sh /usr/local/bin/restore-server.sh 755
}
