#!/usr/bin/env bash
# Installs the implement-ticket skill for every AI coding agent detected on
# this machine. Safe to re-run: existing installs are overwritten in place.
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/Jos-Jerus/implement-ticket/main/install.sh | bash
#   bash install.sh [extra-dir ...]   # also install into extra project dirs
set -euo pipefail

REPO="Jos-Jerus/implement-ticket"
SKILL_NAME="implement-ticket"
TARBALL="https://github.com/${REPO}/archive/refs/heads/main.tar.gz"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
curl -fsSL "$TARBALL" | tar -xz -C "$TMP"
SKILL_FILE="$TMP/${REPO##*/}-main/SKILL.md"
[ -f "$SKILL_FILE" ] || { echo "error: SKILL.md not found in $REPO" >&2; exit 1; }

XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
INSTALLED=0

install_to() { # label target-dir
  mkdir -p "$2"
  cp "$SKILL_FILE" "$2/SKILL.md"
  echo "installed for $1: $2/SKILL.md"
  INSTALLED=$((INSTALLED + 1))
}

# Claude Code — installed or already has ~/.claude
if command -v claude >/dev/null 2>&1 || [ -d "$HOME/.claude" ]; then
  install_to "Claude Code" "$HOME/.claude/skills/$SKILL_NAME"
fi

# Codex CLI
if command -v codex >/dev/null 2>&1 || [ -d "$HOME/.codex" ]; then
  install_to "Codex" "$HOME/.codex/skills/$SKILL_NAME"
fi

# OpenCode
if command -v opencode >/dev/null 2>&1 || [ -d "$XDG_CONFIG_HOME/opencode" ]; then
  install_to "OpenCode" "$XDG_CONFIG_HOME/opencode/skill/$SKILL_NAME"
fi

# Cursor
if command -v cursor-agent >/dev/null 2>&1 || [ -d "$HOME/.cursor" ]; then
  install_to "Cursor" "$HOME/.cursor/skills/$SKILL_NAME"
fi

# Extra project-local dirs passed as arguments
for dir in "$@"; do
  install_to "project ($dir)" "$dir/$SKILL_NAME"
done

if [ "$INSTALLED" -eq 0 ]; then
  echo "no supported agent detected (claude, codex, opencode, cursor)." >&2
  echo "install manually: copy SKILL.md to your agent's skills directory." >&2
  exit 1
fi

echo "done ($INSTALLED location(s)). run: /implement-ticket PROJ-1234"
