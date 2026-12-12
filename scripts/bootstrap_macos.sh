#!/usr/bin/env bash

# Bootstrap a Mac for development: Homebrew and the Brewfile, Rust, uv and its
# tools, mise and its tools, Claude Code, agy, then the dotfiles themselves.
# Safe to rerun: each step skips what is already installed.
# Run: bash scripts/bootstrap_macos.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# install_rust, install_uv, install_python_tools, install_mise, install_claude
. "${SCRIPT_DIR}/bootstrap_common.sh"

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
    echo "--- Installing Brewfile packages ---"
    brew bundle --file "${REPO_DIR}/Brewfile"
}

# ---------------------------------------------------------------------------
# Personal Python CLI tools, on top of the shared ones
# ---------------------------------------------------------------------------

install_personal_python_tools() {
    echo "--- Installing personal Python CLI tools via uv ---"
    local tool
    for tool in arxiv-mcp-server git-filter-repo hf pipreqs; do
        uv tool install --quiet "${tool}"
    done
    uv tool install --quiet pymupdf --with pymupdf4llm
    uv tool install --quiet "git+https://github.com/anilkeshwani/arxivbot"
}

# ---------------------------------------------------------------------------
# Antigravity CLI (agy), with Google's installer. It ends by running
# `agy install`, which may edit ~/.zshrc and friends, and has no flag to skip
# that. Running it before install.py makes that harmless: install.py backs up
# any rc file it finds and replaces it with the tracked symlink. On a rerun the
# installer exits early because agy exists, and agy updates itself.
# ---------------------------------------------------------------------------

install_agy() {
    if command -v agy >/dev/null 2>&1; then
        echo "--- agy already installed ---"
        return
    fi
    echo "--- Installing agy ---"
    curl -fsSL https://antigravity.google/cli/install.sh | bash
}

main() {
    echo "=== Bootstrap starting ==="

    install_xcode_clt
    install_homebrew
    install_rust
    install_uv
    install_python_tools
    install_personal_python_tools
    install_mise
    install_claude
    install_agy
    echo "--- Linking dotfiles ---"
    uv run --script "${REPO_DIR}/install.py"

    echo ""
    echo "=== Bootstrap complete ==="
    echo "Open a new terminal to load the shell config."
}

main "$@"
