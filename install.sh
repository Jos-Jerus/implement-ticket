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

# Claude Code — install into every config dir it might read.
# $CLAUDE_CONFIG_DIR overrides ~/.claude (and can be a colon-separated list),
# so a plain ~/.claude install is invisible to a session that sets it.
claude_dirs=""
if [ -n "${CLAUDE_CONFIG_DIR:-}" ]; then
  # CLAUDE_CONFIG_DIR may be colon-separated; install into each entry.
  IFS=: read -ra _ccd <<< "$CLAUDE_CONFIG_DIR"
  for d in "${_ccd[@]}"; do [ -n "$d" ] && claude_dirs="$claude_dirs $d"; done
fi
# Always also cover the default, unless CLAUDE_CONFIG_DIR already names it.
case " $claude_dirs " in *" $HOME/.claude "*) ;; *) claude_dirs="$claude_dirs $HOME/.claude" ;; esac

if command -v claude >/dev/null 2>&1 || [ -d "$HOME/.claude" ] || [ -n "${CLAUDE_CONFIG_DIR:-}" ]; then
  for d in $claude_dirs; do
    install_to "Claude Code" "$d/skills/$SKILL_NAME"
  done
fi

# Codex CLI — $CODEX_HOME/skills (default ~/.codex). Codex invokes skills by
# description, not as a typed /command, so it won't appear in the / menu.
CODEX_HOME="${CODEX_HOME:-$HOME/.codex}"
CODEX_INSTALLED=0
if command -v codex >/dev/null 2>&1 || [ -d "$CODEX_HOME" ]; then
  install_to "Codex" "$CODEX_HOME/skills/$SKILL_NAME"
  CODEX_INSTALLED=1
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

echo
echo "done ($INSTALLED location(s))."
echo "  Claude Code / Cursor / OpenCode: type  /implement-ticket PROJ-1234"
if [ "$CODEX_INSTALLED" -eq 1 ]; then
  echo "  Codex: skills aren't typed with /. Just say: implement ticket PROJ-1234"
  echo "         (restart Codex or start a new turn so it loads.)"
fi
