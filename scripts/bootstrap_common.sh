# Install steps shared by bootstrap_macos.sh and bootstrap_ubuntu.sh.
# Source it after setting REPO_DIR. Each step skips what is already installed.
#
# No installer here may edit shell files: after install.py runs they are
# symlinks into this repo, and the dotfiles already put ~/.local/bin and
# ~/.cargo/env on PATH.

# Installers below put binaries here; make them visible to later steps.
export PATH="${HOME}/.local/bin:${HOME}/.cargo/bin:${PATH}"

# ---------------------------------------------------------------------------
# Rust (via rustup)
# ---------------------------------------------------------------------------

install_rust() {
    if command -v rustup >/dev/null 2>&1; then
        echo "--- Rust already installed, updating ---"
        rustup update
    else
        echo "--- Installing Rust via rustup ---"
        curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
    fi
    echo "Rust $(rustc --version) installed."
}

# ---------------------------------------------------------------------------
# uv (Python package manager)
# ---------------------------------------------------------------------------

install_uv() {
    if command -v uv >/dev/null 2>&1; then
        echo "--- uv already installed, skipping ---"
        return
    fi
    echo "--- Installing uv ---"
    curl -LsSf https://astral.sh/uv/install.sh | env UV_NO_MODIFY_PATH=1 sh
    echo "uv installed."
}

# ---------------------------------------------------------------------------
# Python CLI tools wrapped by aliases in home/.aliases (black, isort, dog)
#   Installed as isolated uv tools into ~/.local/bin. An activated project
#   venv still takes precedence on PATH.
# ---------------------------------------------------------------------------

install_python_tools() {
    echo "--- Installing Python CLI tools via uv ---"
    local tool
    for tool in black isort pygments; do
        uv tool install --quiet "${tool}"
    done
    echo "Python CLI tools installed."
}

# ---------------------------------------------------------------------------
# mise: installs the Node and standalone CLI versions listed in
#   home/.config/mise/config.toml (why mise: see "Tool versions" in README.md).
#   On macOS mise itself comes from the Brewfile.
#   Resolving "latest" calls the GitHub API, limited to 60 requests/hour
#   without auth; export GITHUB_TOKEN first on a shared or busy IP.
# ---------------------------------------------------------------------------

install_mise() {
    if command -v mise >/dev/null 2>&1; then
        echo "--- mise already installed ---"
    else
        echo "--- Installing mise ---"
        curl -fsSL https://mise.run | sh
    fi
    echo "--- Installing tools from the dotfiles mise config ---"
    # Read the config from the repo: install.py, which links it into
    # ~/.config/mise, may not have run yet
    MISE_GLOBAL_CONFIG_FILE="${REPO_DIR}/home/.config/mise/config.toml" mise install --yes
    echo "mise tools installed."
}

# ---------------------------------------------------------------------------
# Claude Code
# ---------------------------------------------------------------------------

install_claude() {
    if command -v claude >/dev/null 2>&1; then
        echo "--- Claude Code already installed, skipping ---"
        return
    fi
    echo "--- Installing Claude Code ---"
    curl -fsSL https://claude.ai/install.sh | bash
    echo "Claude Code installed."
}
