# macOS

`bootstrap.sh --<profile>` sets up the Mac. There is no default: no flag or two flags stop with the list of profiles.

- `--personal` - my own Mac: everything
- `--work` - a work Mac: leaves out personal services, apps and repos

A profile is `profiles/<name>.sh`. The modules `bootstrap.sh` runs, in order, each in `modules/<name>.sh`:

- `preflight` - checks the machine can run the bootstrap
- `packages` - command-line tools, GitHub access and the dotfiles clone
- `settings` - macOS defaults
- `apps` - apps from the cask lists in `packages/` and fonts. Move a line between `casks.txt` (every profile) and `casks-personal.txt` (`--personal` only) to change who gets an app.
- `repos` - my active GitHub repos and the neovim setup
- `manual` - lists the steps left to do by hand
