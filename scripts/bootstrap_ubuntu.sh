#!/usr/bin/env bash

# Bootstrap a fresh Ubuntu/Linux instance for development.
# Works with or without root — falls back to Homebrew when sudo is unavailable.
# Run: bash scripts/bootstrap_ubuntu.sh
#   BOOTSTRAP_SUDO=no bash scripts/bootstrap_ubuntu.sh   # force Homebrew
#   BOOTSTRAP_SUDO=yes bash scripts/bootstrap_ubuntu.sh  # force apt via sudo

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
export DEBIAN_FRONTEND=noninteractive

# install_rust, install_uv, install_python_tools, install_mise, install_claude,
# install_codex, install_agy
. "${SCRIPT_DIR}/bootstrap_common.sh"

# ---------------------------------------------------------------------------
# Privilege detection
#   Decided once, up front, so the password prompt (if any) comes first.
#   We use sudo when we are root, have passwordless sudo, or belong to an
#   admin group (sudo, admin, wheel) and enter the password at the prompt.
#   Without a terminal to prompt on, or when the password is refused, we fall
#   back to Homebrew. BOOTSTRAP_SUDO=yes|no overrides the detection.
#   SUDO: prefix for commands that need root. Empty when already root,
#         "sudo" otherwise. Only meaningful when can_sudo returns 0.
# ---------------------------------------------------------------------------

SUDO=""
if [ "$(id -u)" -ne 0 ]; then
    SUDO="sudo"
fi

detect_sudo() {
    case "${BOOTSTRAP_SUDO:-auto}" in
        yes)
            if [ "$(id -u)" -ne 0 ] && ! sudo -v; then
                echo "ERROR: BOOTSTRAP_SUDO=yes but sudo failed." >&2
                exit 1
            fi
            return 0
            ;;
        no)
            return 1
            ;;
        auto) ;;
        *)
            echo "ERROR: BOOTSTRAP_SUDO must be yes, no or auto, not '${BOOTSTRAP_SUDO}'." >&2
            exit 1
            ;;
    esac
    [ "$(id -u)" -eq 0 ] && return 0
    command -v sudo >/dev/null 2>&1 || return 1
    sudo -n true 2>/dev/null && return 0
    # A password is needed. Only ask users in an admin group, so that HPC users
    # without sudo rights are not prompted (and not reported to the admins).
    id -nG | tr ' ' '\n' | grep -qxE 'sudo|admin|wheel' || return 1
    [ -t 0 ] || return 1
    echo "--- sudo needs your password to install apt packages ---"
    echo "    (Ctrl+C and rerun with BOOTSTRAP_SUDO=no to use Homebrew instead)"
    if ! sudo -v; then
        echo "--- sudo failed, falling back to Homebrew ---"
        return 1
    fi
}

HAVE_SUDO=0
if detect_sudo; then
    HAVE_SUDO=1
fi

can_sudo() {
    [ "${HAVE_SUDO}" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Fix ownership of user directories
#   On some Ubuntu images, ~/.config and ~/.local are created by root (e.g.
#   via system pip). Many user-level tools (uv, mise, etc.) need to write
#   here, so ensure the current user owns them.
# ---------------------------------------------------------------------------

fix_dir_ownership() {
    local dir="$1"
    if [ -d "${dir}" ] && [ "$(stat -c '%u' "${dir}")" != "$(id -u)" ]; then
        if can_sudo; then
            $SUDO chown -R "$(id -u):$(id -g)" "${dir}"
            echo "Fixed ownership of ${dir}"
        else
            echo "ERROR: ${dir} is not owned by you and no sudo available." >&2
            exit 1
        fi
    fi
}

fix_dir_ownership "${HOME}/.config"
fix_dir_ownership "${HOME}/.local"

# ---------------------------------------------------------------------------
# APT packages (requires root or sudo)
# ---------------------------------------------------------------------------

install_apt_packages() {
    echo "--- Installing apt packages via apt ---"
    $SUDO apt-get update -qq
    $SUDO apt-get install -y -qq \
        build-essential \
        bubblewrap \
        curl \
        wget \
        unzip \
        git \
        git-lfs \
        vim \
        tmux \
        tree \
        bat \
        ripgrep \
        fd-find \
        fzf \
        jq \
        ncdu \
        htop \
        procps \
        zsh \
        >/dev/null
    git lfs install
    echo "apt packages installed."
}

# ---------------------------------------------------------------------------
# Symlinks for Ubuntu-renamed binaries
#   Ubuntu installs bat as "batcat" and fd as "fdfind" due to name conflicts.
#   Create symlinks in ~/.local/bin so the standard names work everywhere.
#   Only needed for the apt path — Homebrew uses the standard names.
# ---------------------------------------------------------------------------

setup_apt_symlinks() {
    echo "--- Setting up binary symlinks ---"
    mkdir -p "${HOME}/.local/bin"
    local pair name target
    for pair in bat:batcat fd:fdfind; do
        name="${pair%%:*}"
        target="$(command -v "${pair#*:}" || true)"
        if [ -z "${target}" ]; then
            echo "WARNING: ${pair#*:} not found on PATH, skipping ${name} symlink" >&2
        elif [ ! -e "${HOME}/.local/bin/${name}" ]; then
            ln -s "${target}" "${HOME}/.local/bin/${name}"
            echo "Linked ~/.local/bin/${name} -> ${target}"
        fi
    done
}

# ---------------------------------------------------------------------------
# Homebrew on Linux (rootless fallback)
# ---------------------------------------------------------------------------

install_homebrew() {
    if command -v brew >/dev/null 2>&1; then
        echo "--- Homebrew already installed ---"
        return
    fi
    echo "--- Installing Homebrew (no root required) ---"
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    # Add brew to PATH for the rest of this script
    eval "$("${HOME}/.linuxbrew/bin/brew" shellenv 2>/dev/null || "/home/linuxbrew/.linuxbrew/bin/brew" shellenv)"
    echo "Homebrew installed."
}

install_brew_packages() {
    echo "--- Installing packages via Homebrew ---"
    brew install \
        gcc \
        curl \
        wget \
        unzip \
        git \
        git-lfs \
        vim \
        tmux \
        tree \
        bat \
        ripgrep \
        fd \
        fzf \
        jq \
        ncdu \
        htop \
        zsh
    git lfs install
    echo "Homebrew packages installed."
}

# ---------------------------------------------------------------------------
# System packages — dispatches to apt or Homebrew based on privileges
# ---------------------------------------------------------------------------

install_system_packages() {
    if can_sudo; then
        install_apt_packages
        setup_apt_symlinks
    else
        echo "--- No root/sudo access detected, using Homebrew ---"
        install_homebrew
        install_brew_packages
    fi
}

# ---------------------------------------------------------------------------
# Set zsh as default shell
#   Uses chsh when we have root/sudo. On HPC clusters without sudo, chsh
#   won't work — the bootstrap prints a hint to add 'exec zsh' to .bashrc
#   as a workaround (the dotfiles installer will overwrite .bashrc anyway,
#   so this is safe to do before running install.py).
# ---------------------------------------------------------------------------

set_default_shell_zsh() {
    local zsh_path
    # `|| true`: under set -e a missing zsh would abort the whole script here,
    # making the graceful-skip branch below unreachable
    zsh_path="$(command -v zsh || true)"
    if [ -z "${zsh_path}" ]; then
        echo "--- zsh not found, skipping default shell change ---"
        return
    fi
    if [ "$(basename "${SHELL}")" = "zsh" ]; then
        echo "--- zsh is already the default shell, skipping ---"
        return
    fi
    if can_sudo; then
        echo "--- Setting zsh as default shell ---"
        # Ensure zsh is listed in /etc/shells — chsh rejects unlisted shells
        if ! grep -qx "${zsh_path}" /etc/shells 2>/dev/null; then
            echo "${zsh_path}" | $SUDO tee -a /etc/shells >/dev/null
        fi
        $SUDO chsh -s "${zsh_path}" "$(whoami)"
        echo "Default shell set to ${zsh_path}."
    else
        echo "--- Cannot change default shell without sudo ---"
        echo "    Workaround: add 'exec zsh' to the end of ~/.bashrc"
    fi
}

# ---------------------------------------------------------------------------
# Ghostty terminfo
#   Compiles the xterm-ghostty terminfo entry so that SSH sessions from
#   Ghostty on macOS work correctly (clear, Ctrl+L, tmux, etc.).
#   tic installs to ~/.terminfo/ as a regular user, or /usr/share/terminfo/
#   as root — no special handling needed.
# ---------------------------------------------------------------------------

install_ghostty_terminfo() {
    if infocmp xterm-ghostty >/dev/null 2>&1; then
        echo "--- xterm-ghostty terminfo already installed, skipping ---"
        return
    fi
    echo "--- Installing xterm-ghostty terminfo ---"
    tic -x "${REPO_DIR}/data/xterm-ghostty.terminfo"
    echo "xterm-ghostty terminfo installed."
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

main() {
    echo "=== Bootstrap starting ==="

    install_system_packages
    set_default_shell_zsh
    install_ghostty_terminfo
    install_rust
    install_uv
    install_python_tools
    install_mise
    install_claude
    install_codex
    install_agy

    echo ""
    echo "=== Bootstrap complete ==="
    echo "Next steps:"
    echo "  1. Set up SSH keys and clone dotfiles"
    echo "  2. Run: ~/.local/bin/uv run --script install.py"
    echo "  3. Open a new shell session"
}

main "$@"
