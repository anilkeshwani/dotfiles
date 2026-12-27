#!/usr/bin/env bash

# Register the Perplexity Computer MCP server with the main and extra Claude Code seats.
# Run on each host: bash scripts/register_perplexity_computer_mcp.sh
#
# User-scoped MCP servers live in each seat's .claude.json, which install.py never
# links, so each host needs this once. A registered server is left alone, so
# reruns are safe. Sign in afterwards with /mcp inside `claude` and `claude-extra`:
# each seat keeps its own login.
#
# Computer spends Perplexity account credits, which the Max plan includes
# monthly. Perplexity's search API server (api.perplexity.ai/mcp) is left out
# because it bills API credits that the subscription does not include.

set -euo pipefail

NAME="perplexity-computer"
URL="https://www.perplexity.ai/rest/computer/mcp"

if ! command -v claude >/dev/null 2>&1; then
    echo "claude not found on PATH" >&2
    exit 1
fi

# Takes a label, then the command prefix that selects the seat.
register() {
    local seat="$1"
    shift
    if "$@" claude mcp get "$NAME" >/dev/null 2>&1; then
        echo "$seat: $NAME already registered"
    else
        echo "$seat: registering $NAME"
        "$@" claude mcp add --scope user --transport http "$NAME" "$URL"
    fi
}

# Unsetting CLAUDE_CONFIG_DIR selects the main seat even when this runs from a
# claude-extra session.
register "main seat" env -u CLAUDE_CONFIG_DIR

EXTRA_DIR="${CLAUDE_CONFIG_DIR_EXTRA:-$HOME/.claude-extra}"
if [ -d "$EXTRA_DIR" ]; then
    register "extra seat" env CLAUDE_CONFIG_DIR="$EXTRA_DIR"
else
    echo "extra seat: $EXTRA_DIR not found, skipping"
fi
