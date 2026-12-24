# Debian

`bootstrap.sh --<profile>` runs the modules the profile lists, in order. There is no default: no flag or two flags stop with the list of profiles.

| Profile | Modules | Used by |
| --- | --- | --- |
| `--atlas` | `base devtools users access secrets apps health backups` | atlas, the home server |
| `--wsl` | `wsl base devtools users repos` | a Debian distro in WSL2 on Windows |

A profile is `profiles/<name>.sh`. It sets `MODULES`, and any variables the modules read:

- `MISE_SYSTEM_WIDE` - `1` installs the mise tools for all users (see [mise](#mise)). Unset, they go in the user's home like on macOS.
- `INSTALL_CLAUDE` - `1` installs Claude Code in the user's home.
- `SETUP_GITEA` - `1` logs `tea` in to Gitea and uploads an SSH key.
- `CLONE_ACTIVE_REPOS` - `1` clones my active GitHub repos as well as the neovim config. Unset, `repos` clones only the neovim config.

The modules, each in `modules/<name>.sh`:

- `preflight` - checks the machine fits the profile. Runs first in every profile, and stops `--wsl` outside WSL and `--atlas` inside it.
- `wsl` - WSL-only config, in the distro and on the Windows side. It stops when a change needs the distro to restart: run `wsl --shutdown` in PowerShell, open Debian and rerun. The restart also applies `.wslconfig`.
- `base` - system packages from the manifests in `packages/`, and unattended upgrades
- `devtools` - dev tools, GitHub access and the dotfiles clone
- `users` - the user's groups and shell
- `access` - SSH and remote access
- `secrets` - the keys sops decrypts with
- `apps` - the compose stack and the user it runs as
- `health` - upgrade policy, firewall and logs
- `backups` - scheduled backups and the restore script
- `repos` - my active GitHub repos and the neovim setup

[`lib.sh`](./lib.sh) holds the helpers more than one module uses.

## mise

By default mise tools are installed in the user's home, like on macOS, and `sync_dots` links `~/.config/mise`. Upgrade with `mise upgrade`.

With `MISE_SYSTEM_WIDE=1` (`--atlas`) the tools go in `/usr/local/share/mise`, owned by root, for all users. `/etc/mise/config.toml` links to `.config/mise/config.toml` in the dotfiles clone. root runs restic and the `apps` user runs sops. `/usr/local/bin/restic` and `/usr/local/bin/sops` link into that install for them.

- Upgrade: `sudo mise upgrade`
- Install a tool added to the config: `sudo mise install --system && sudo mise reshim --system`
- Remove an old version: `sudo mise uninstall <tool>@<version>`

A plain `mise install` without sudo puts a second copy of the tool under `~/.local/share/mise`.
