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

# Writes the Codex agents/openai.yaml manifest so the skill shows in the
# $-mention picker with a display name (matches Codex's built-in skills).
write_codex_manifest() { # skill-dir
  mkdir -p "$1/agents"
  cat > "$1/agents/openai.yaml" <<'YAML'
interface:
  display_name: "Implement Ticket"
  short_description: "Take a Jira ticket to a draft PR"
policy:
  allow_implicit_invocation: true
YAML
}

# Codex — official scan path is $HOME/.agents/skills; the bundled installer
# also uses $CODEX_HOME/skills. Install to both so any build finds it. Codex
# invokes skills with $name (or the /skills picker), not /name.
CODEX_HOME="${CODEX_HOME:-$HOME/.codex}"
CODEX_INSTALLED=0
if command -v codex >/dev/null 2>&1 || [ -d "$CODEX_HOME" ] || [ -d "$HOME/.agents/skills" ]; then
  for d in "$HOME/.agents/skills/$SKILL_NAME" "$CODEX_HOME/skills/$SKILL_NAME"; do
    install_to "Codex" "$d"
    write_codex_manifest "$d"
  done
  CODEX_INSTALLED=1
fi

# OpenCode — skills live in the PLURAL skills/ dir and are invoked by @mention
# or auto-loaded. For a typed /implement-ticket, OpenCode needs a command file.
OPENCODE_INSTALLED=0
if command -v opencode >/dev/null 2>&1 || [ -d "$XDG_CONFIG_HOME/opencode" ]; then
  install_to "OpenCode" "$XDG_CONFIG_HOME/opencode/skills/$SKILL_NAME"
  mkdir -p "$XDG_CONFIG_HOME/opencode/commands"
  cat > "$XDG_CONFIG_HOME/opencode/commands/$SKILL_NAME.md" <<'MD'
---
description: "Implement a Jira ticket end to end: read, plan, code, test, validate, commit, open a draft PR."
---
Run the implement-ticket workflow for ticket: $ARGUMENTS

Use the implement-ticket skill: read the ticket (jira-cli first, then acli,
else ask me to paste it), find the target repo, learn its validation command
and commit format from the repo itself, plan with me, then implement, test,
validate, commit, push, and open a draft PR.
MD
  echo "installed for OpenCode command: $XDG_CONFIG_HOME/opencode/commands/$SKILL_NAME.md"
  OPENCODE_INSTALLED=1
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
echo "done ($INSTALLED location(s)). Restart the agent (or start a new session) so it loads."
echo "  Claude Code / Cursor: type  /$SKILL_NAME PROJ-1234"
if [ "$OPENCODE_INSTALLED" -eq 1 ]; then
  echo "  OpenCode: type  /$SKILL_NAME PROJ-1234   (or @$SKILL_NAME to load the skill)"
fi
if [ "$CODEX_INSTALLED" -eq 1 ]; then
  echo "  Codex: type  \$$SKILL_NAME   (dollar-sign, not slash), or /skills to pick"
fi
