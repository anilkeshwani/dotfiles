# ~/.zshenv — sourced by every zsh, before /etc/zsh/zshrc and ~/.zshrc.

# Debian/Ubuntu's /etc/zsh/zshrc runs its own compinit (writing a stray ~/.zcompdump)
# unless this is set; ~/.zshrc runs compinit itself with the dump under ~/.cache.
skip_global_compinit=1

# Non-interactive, non-login zsh (zsh -c, agent and script commands) reads only this
# file, so Linuxbrew goes on PATH here. Not mirrored for macOS: /etc/zprofile's
# path_helper reorders PATH after this file, and .env_macos's HOMEBREW_PREFIX guard
# would then leave Homebrew behind /usr/bin in login shells.
[[ $OSTYPE == linux* && -f "${HOME}/.env_linux" ]] && . "${HOME}/.env_linux"
