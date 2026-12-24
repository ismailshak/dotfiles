# Bootstrap

Set up a fresh Mac or Debian server.

macOS, with a profile flag from [`macos/profiles`](./macos/profiles) (`--personal` or `--work`):

```sh
curl -fsSL https://raw.githubusercontent.com/ismailshak/dotfiles/main/.bootstrap/install.sh | sh -s -- --personal
```

Debian, with a profile flag from [`debian/profiles`](./debian/profiles) (`--wsl` or `--atlas`):

```sh
wget -qO- https://raw.githubusercontent.com/ismailshak/dotfiles/main/.bootstrap/install.sh | sh -s -- --wsl
```

For `--wsl`, run the Windows script below first: it installs Debian, sets up WSL and prints the commands to bootstrap the distro. A fresh WSL Debian has no `wget`, so those start by installing it. Without the Windows script, `--wsl` stops once after writing `/etc/wsl.conf`: run `wsl --shutdown` in PowerShell, open Debian again and rerun the same command.

Windows, in PowerShell, before bootstrapping the Debian distro in WSL:

```powershell
irm https://raw.githubusercontent.com/ismailshak/dotfiles/main/.bootstrap/windows/bootstrap.ps1 | iex
```

[`install.sh`](./install.sh) clones this repo to `/tmp/dotfiles` and runs `macos/bootstrap.sh` or `debian/bootstrap.sh`, depending on the OS. `bootstrap.sh` runs the platform's modules in order. The profile sets what differs between machines, and on Debian which modules run. Output goes to `/tmp/bootstrap-log.log`.

To run a single module, add `--only <module>` after the profile flag in the install command:

```sh
curl -fsSL https://raw.githubusercontent.com/ismailshak/dotfiles/main/.bootstrap/install.sh | sh -s -- --personal --only <module>
wget -qO- https://raw.githubusercontent.com/ismailshak/dotfiles/main/.bootstrap/install.sh | sh -s -- --wsl --only <module>
```

If the repo is already cloned, `bash <repo>/.bootstrap/<platform>/bootstrap.sh --<profile> --only <module>` does the same without pulling.
