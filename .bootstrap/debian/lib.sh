#!/usr/bin/env bash
#
# .bootstrap/debian/lib.sh - helpers used by more than one module. bootstrap.sh sources it.

MISE_SYSTEM_INSTALLS="/usr/local/share/mise/installs"

# in_group <user> <group>: reads the group database. It is true as soon as usermod has run, before the next login.
in_group() { [[ " $(id -nG "$1" 2>/dev/null) " == *" $2 "* ]]; }

create_apps_user() {
  sudo useradd --system --create-home --home-dir "$APPS_DIR" \
    --shell /usr/sbin/nologin "$APPS_USER"
}

# One binary from a GitHub release: latest tag → matching asset → /usr/local/bin.
install_from_github() {
  local repo=$1 asset=$2 binary=$3 url tmp
  url=$(curl -fsSL "https://api.github.com/repos/${repo}/releases/latest" |
    grep browser_download_url | grep "$asset" | cut -d'"' -f4 | head -n1)

  echo "Installing $binary from $repo ($url)"

  tmp=$(mktempd)
  curl -fsSL "$url" -o "$tmp/dl"

  case "$url" in
  *.tar.gz | *.tgz)
    tar -xzf "$tmp/dl" -C "$tmp" 2>/dev/null
    ;;
  *.tar.bz2)
    tar -xjf "$tmp/dl" -C "$tmp" 2>/dev/null
    ;;
  *.tar)
    tar -xf "$tmp/dl" -C "$tmp" 2>/dev/null
    ;;
  *.zip)
    unzip -q "$tmp/dl" -d "$tmp"
    ;;
  *.bz2)
    bunzip2 -c "$tmp/dl" >"$tmp/$binary"
    ;;
  *.gz)
    gunzip -c "$tmp/dl" >"$tmp/$binary"
    ;;
  *)
    cp "$tmp/dl" "$tmp/$binary"
    ;;
  esac

  # Find the binary in extracted files (or use the decompressed one)
  local bin_path
  bin_path=$(find "$tmp" -name "$binary" -type f | head -1)
  install_system_file "$bin_path" "/usr/local/bin/$binary" 0755
}

# link_mise_binary <tool>: links /usr/local/bin/<tool> to the binary inside the system mise install.
link_mise_binary() {
  local src="$MISE_SYSTEM_INSTALLS/$1/latest/$1"
  test -x "$src" || {
    echo "$src is missing: run sudo mise install --system"
    return 1
  }
  sudo ln -sfn "$src" "/usr/local/bin/$1"
}

mise_binary_linked() { [[ $(readlink "/usr/local/bin/$1") == "$MISE_SYSTEM_INSTALLS/$1/latest/$1" ]]; }
