CURRENT_DIR := $(realpath $(dir $(lastword $(MAKEFILE_LIST))))

sync_dots:
	[ -e ~/.zsh ] || ln -s $(CURRENT_DIR)/.zsh ~/.zsh
	[ -e ~/.gitconfig ] || ln -s $(CURRENT_DIR)/.gitconfig ~/.gitconfig
	[ -e ~/.tmux.conf ] || ln -s $(CURRENT_DIR)/.tmux.conf ~/.tmux.conf
	[ -e ~/.hushlogin ] || ln -s $(CURRENT_DIR)/.hushlogin ~/.hushlogin
	[ ! -x ~/.local/bin/claude ] || [ -e ~/.claude/statusline.sh ] || { mkdir -p ~/.claude && ln -s $(CURRENT_DIR)/.claude/statusline.sh ~/.claude/statusline.sh; }
	
	@for item in $(CURRENT_DIR)/.config/*; do \
	target="$$HOME/.config/$$(basename $$item)"; \
	[ -e "$$target" ] || ln -s "$$item" "$$target"; \
	done

	touch $(HOME)/.zshrc
	grep -qxF '[ -f ~/.zsh/config.zsh ] && source ~/.zsh/config.zsh' $(HOME)/.zshrc || echo '[ -f ~/.zsh/config.zsh ] && source ~/.zsh/config.zsh' >> $(HOME)/.zshrc

	# .zshenv runs for every zsh, incl. non-interactive `zsh -c` (skhd, launchd).
	# Prepend the source line (plus a blank line) so machine-local entries below can override it.
	# `cat >` instead of `mv` keeps ~/.zshenv's inode, so a symlinked .zshenv survives.
	touch $(HOME)/.zshenv
	grep -qxF '[ -f ~/.zsh/env.zsh ] && source ~/.zsh/env.zsh' $(HOME)/.zshenv || { \
	tmp=$$(mktemp) && \
	{ echo '[ -f ~/.zsh/env.zsh ] && source ~/.zsh/env.zsh'; echo; cat $(HOME)/.zshenv; } > "$$tmp" && \
	cat "$$tmp" > $(HOME)/.zshenv && rm -f "$$tmp"; \
	}

	# .gitconfig includes ~/.gitconfig_local for machine-local settings
	touch $(HOME)/.gitconfig_local


sync_icons:
	cp -f $(CURRENT_DIR)/icons/wezterm.icns /Applications/WezTerm.app/Contents/Resources/terminal.icns
	rm -f /var/folders/*/*/*/com.apple.dock.iconcache
	rm -rf /var/folders/*/*/*/com.apple.iconservices*

sync_fonts:
	-cp -vn $(CURRENT_DIR)/fonts/* ~/Library/Fonts/
