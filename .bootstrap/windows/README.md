# Windows

`bootstrap.ps1` sets up Windows for development in a Debian WSL2 distro. Every step checks whether it already ran, so it can be rerun. Run it in PowerShell, from a clone or straight from the web:

```powershell
irm https://raw.githubusercontent.com/ismailshak/dotfiles/main/.bootstrap/windows/bootstrap.ps1 | iex
```

While it runs:

- Installing Debian opens it in the same window and asks for a Linux user name and password. Type `exit` to hand the window back to the script. If Windows asks for a restart, restart and run the script again.
- Applying the WSL config runs `wsl --shutdown`, which also stops any other running distro.
- If Windows Terminal has never run, the script opens it once. Its `settings.json` can't have comments or trailing commas, because Windows PowerShell can't parse them.

The script ends with the commands to open Debian and bootstrap it.

Tailscale, Docker Desktop and GPU drivers are not installed.
