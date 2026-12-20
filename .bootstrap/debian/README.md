# Debian

`bootstrap.sh --<profile>` runs the modules the profile lists, in order. There is no default: no flag or two flags stop with the list of profiles.

| Profile | Modules | Used by |
| --- | --- | --- |
| `--atlas` | `base devtools users access secrets apps health backups` | atlas, the home server |
| `--wsl` | `wsl base devtools users repos` | a Debian distro in WSL2 on Windows |

A profile is `profiles/<name>.sh`. It sets `MODULES`, and any variables the modules read:

- `MISE_SYSTEM_WIDE` - `1` installs the mise tools for all users (see [mise](#mise)). Unset, they go in the user's home like on macOS. Only `--atlas` sets it. Preflight stops `--wsl` outside WSL and `--atlas` inside it, by checking `$WSL_DISTRO_NAME`.

The modules:

- `preflight` - debian, WSL or not, internet, sudo. Runs first in every profile.
- `wsl` - `/etc/wsl.conf` (systemd on, no Windows PATH), `win32yank.exe`, the `code` link. It sets each key without touching the rest of the file. It stops when it changed `wsl.conf`, or while the Windows PATH is still appended, until the distro restarts: run `wsl --shutdown` in PowerShell, open Debian and rerun. The restart also applies `.wslconfig`.
- `base` - apt, GitHub releases, the daily unattended-upgrades run
- `devtools` - mise and its tools, docker and its daemon config, gh, the git identity prompt, dotfiles, terminfo
- `users` - sudo, docker and adm groups, zsh
- `access` - authorized key, sshd hardening, mDNS packages and config, tailscale
- `secrets` - age keys for sops, the sops link
- `apps` - the `apps` service user, the compose stack as a systemd service
- `health` - the unattended-upgrades policy, ufw, journald config
- `backups` - the restic link, restic timer, backup and restore scripts
- `repos` - clones my GitHub repos, links the neovim config and restores its plugins

[`lib.sh`](./lib.sh) holds the helpers more than one module uses.

## mise

By default mise tools are installed in the user's home, like on macOS, and `sync_dots` links `~/.config/mise`. Upgrade with `mise upgrade`.

With `MISE_SYSTEM_WIDE=1` (`--atlas`) the tools go in `/usr/local/share/mise`, owned by root, for all users. `/etc/mise/config.toml` links to `.config/mise/config.toml` in the dotfiles clone. root runs restic and the `apps` user runs sops. `/usr/local/bin/restic` and `/usr/local/bin/sops` link into that install for them.

- Upgrade: `sudo mise upgrade`
- Install a tool added to the config: `sudo mise install --system && sudo mise reshim --system`
- Remove an old version: `sudo mise uninstall <tool>@<version>`

A plain `mise install` without sudo puts a second copy of the tool under `~/.local/share/mise`.
