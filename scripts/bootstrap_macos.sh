#!/usr/bin/env bash

# Bootstrap a Mac for development: Homebrew and the Brewfile, Rust, uv and its
# tools, mise and its tools, Claude Code, then the dotfiles themselves.
# Safe to rerun: each step skips what is already installed.
# Run: bash scripts/bootstrap_macos.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Installers below put binaries here; make them visible to later steps.
export PATH="${HOME}/.local/bin:${HOME}/.cargo/bin:${PATH}"

# ---------------------------------------------------------------------------
# Xcode Command Line Tools (git, clang; Homebrew needs them)
# ---------------------------------------------------------------------------

install_xcode_clt() {
    if xcode-select -p >/dev/null 2>&1; then
        echo "--- Xcode Command Line Tools already installed ---"
        return
    fi
    echo "--- Installing Xcode Command Line Tools ---"
    xcode-select --install
    echo "Finish the installer dialog, then rerun this script."
    exit 1
}

# ---------------------------------------------------------------------------
# Homebrew and the Brewfile
# ---------------------------------------------------------------------------

install_homebrew() {
    if [ ! -x /opt/homebrew/bin/brew ]; then
        echo "--- Installing Homebrew ---"
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    fi
    eval "$(/opt/homebrew/bin/brew shellenv)"
}

install_brew_packages() {
    echo "--- Installing Brewfile packages ---"
    brew bundle --file "${REPO_DIR}/Brewfile"
}

# ---------------------------------------------------------------------------
# Rust (via rustup). The dotfiles source ~/.cargo/env, so the installer
# must not edit shell files.
# ---------------------------------------------------------------------------

install_rust() {
    if command -v rustup >/dev/null 2>&1; then
        echo "--- Rust already installed, updating ---"
        rustup update
        return
    fi
    echo "--- Installing Rust via rustup ---"
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
}

# ---------------------------------------------------------------------------
# uv and the Python CLI tools. home/.env puts ~/.local/bin on PATH, so the
# installer must not edit shell files.
# ---------------------------------------------------------------------------

install_uv() {
    if command -v uv >/dev/null 2>&1; then
        echo "--- uv already installed ---"
        return
    fi
    echo "--- Installing uv ---"
    curl -LsSf https://astral.sh/uv/install.sh | env UV_NO_MODIFY_PATH=1 sh
}

install_python_tools() {
    echo "--- Installing Python CLI tools via uv ---"
    # black, isort and pygments back aliases in home/.aliases
    local tool
    for tool in black isort pygments arxiv-mcp-server git-filter-repo hf pipreqs; do
        uv tool install --quiet "${tool}"
    done
    uv tool install --quiet pymupdf --with pymupdf4llm
    uv tool install --quiet "git+https://github.com/anilkeshwani/arxivbot"
}

# ---------------------------------------------------------------------------
# mise: installs the Node and standalone CLI versions listed in
#   home/.config/mise/config.toml (why mise: see "Tool versions" in README.md).
#   mise itself comes from the Brewfile.
# ---------------------------------------------------------------------------

install_mise_tools() {
    echo "--- Installing tools from the dotfiles mise config ---"
    # Point at the repo copy: install.py, which links ~/.config/mise, runs last
    MISE_GLOBAL_CONFIG_FILE="${REPO_DIR}/home/.config/mise/config.toml" mise install --yes
}

# ---------------------------------------------------------------------------
# Claude Code
# ---------------------------------------------------------------------------

install_claude() {
    if command -v claude >/dev/null 2>&1; then
        echo "--- Claude Code already installed ---"
        return
    fi
    echo "--- Installing Claude Code ---"
    curl -fsSL https://claude.ai/install.sh | bash
}

# ---------------------------------------------------------------------------
# Dotfiles
# ---------------------------------------------------------------------------

install_dotfiles() {
    echo "--- Linking dotfiles ---"
    uv run --script "${REPO_DIR}/install.py"
}

main() {
    echo "=== Bootstrap starting ==="

    install_xcode_clt
    install_homebrew
    install_brew_packages
    install_rust
    install_uv
    install_python_tools
    install_mise_tools
    install_claude
    install_dotfiles

    echo ""
    echo "=== Bootstrap complete ==="
    echo "Open a new terminal to load the shell config."
}

main "$@"
