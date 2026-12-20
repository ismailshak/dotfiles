#!/usr/bin/env bash
#
# .bootstrap/debian/modules/health.sh - configure system health features like auto-updates, firewall, and logging.

LAN_IFACE="$(ip route show default | awk '{print $5}' | head -n1)"
LAN_SUBNET="$(ip route show dev "$LAN_IFACE" proto kernel | awk '{print $1}' | head -n1)"

UNATTENDED_UPGRADES_LOCAL="/etc/apt/apt.conf.d/52unattended-upgrades-local"

ufw_active() { sudo ufw status 2>/dev/null | grep -q '^Status: active'; }

configure_firewall() {
  sudo apt-get install -y ufw
  sudo ufw default deny incoming
  sudo ufw default allow outgoing
  sudo ufw allow from 100.64.0.0/10 to any port 22 proto tcp # tailnet
  sudo ufw allow from "$LAN_SUBNET" to any port 22 proto tcp # your LAN
  sudo ufw --force enable
}

JOURNALD_SIZE_CONF="/etc/systemd/journald.conf.d/00-size.conf"
limit_journal_size() {
  install_system_file config/systemd/journald-00-size.conf "$JOURNALD_SIZE_CONF"
  sudo systemctl restart systemd-journald
}

run_health() {
  phase "System Health"
  step "unattended-upgrades policy" cmp -s config/apt/52unattended-upgrades-local "$UNATTENDED_UPGRADES_LOCAL" -- install_system_file config/apt/52unattended-upgrades-local "$UNATTENDED_UPGRADES_LOCAL"
  step "firewall" ufw_active -- configure_firewall
  step "journal size limit" cmp -s config/systemd/journald-00-size.conf "$JOURNALD_SIZE_CONF" -- limit_journal_size
}
