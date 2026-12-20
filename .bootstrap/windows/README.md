# Windows

`bootstrap.ps1` sets up Windows for development in a Debian WSL2 distro. Every step checks whether it already ran, so it can be rerun. Run it in PowerShell, from a clone or straight from the web:

```powershell
irm https://raw.githubusercontent.com/ismailshak/dotfiles/main/.bootstrap/windows/bootstrap.ps1 | iex
```

1. `wsl --install -d Debian`. It opens Debian in the same window and asks for a Linux user name and password. Type `exit` to hand the window back to the script. If Windows asks for a restart, restart and run the script again.
2. `%USERPROFILE%\.wslconfig` with mirrored networking and a memory cap of half the machine's RAM. WSL reads it at startup, so the Debian bootstrap stops once for a `wsl --shutdown` that applies it.
3. WezTerm and VS Code with winget (VS Code per user, because the Debian `code` link points into the user profile), and the VS Code WSL extension.
4. The CommitMono fonts from [`fonts`](../../fonts), installed for the current user.
5. `WEZTERM_CONFIG_FILE`, pointing at the WezTerm config in the Debian clone. The clone exists after the Debian bootstrap, so run the script again after it.

Tailscale, Docker Desktop and GPU drivers are not installed.
