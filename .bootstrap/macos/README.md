# macOS

The modules `bootstrap.sh` runs, in order, each in `modules/<name>.sh`.

- `preflight` - checks the machine can run the bootstrap
- `packages` - command-line tools, GitHub access and the dotfiles clone
- `settings` - macOS defaults
- `apps` - apps from `packages/casks.txt`, fonts and icons
- `repos` - my GitHub repos and the neovim setup
- `manual` - lists the steps left to do by hand
