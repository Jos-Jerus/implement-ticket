# implement-ticket

A Claude Code plugin that takes a Jira ticket from backlog to draft PR.

## What it does

When you say `/implement-ticket PROJ-1234`, Claude:

1. Reads the Jira ticket (via jira-cli, `acli`, or pasted by you)
2. Transitions it to "In Progress"
3. Finds the target repo (from the ticket, the working directory, or by asking)
4. **Learns the repo's conventions from the repo itself:**
   - Validation command — from Makefile targets, CI workflows, or `package.json` scripts
   - Commit format — from git history (ticket prefixes, Conventional Commits, DCO sign-offs)
   - Branch naming and push target — from remotes and recent branches
5. Plans the implementation (with your approval)
6. Writes code and tests
7. Runs the discovered validation command
8. Commits in the repo's own format
9. Pushes and opens a draft PR
10. Monitors CI until green

## Install

One command, works for Claude Code, Codex, OpenCode, and Cursor — the installer detects which agents you have and installs the skill for each:

```bash
curl -fsSL https://raw.githubusercontent.com/Jos-Jerus/implement-ticket/main/install.sh | bash
```

Prefer to review first? Clone and run locally:

```bash
git clone https://github.com/Jos-Jerus/implement-ticket.git
cd implement-ticket && bash install.sh
```

Manual install (any agent): copy `SKILL.md` to your agent's skills directory, e.g.:

| Agent | Skills directory |
|-------|-----------------|
| Claude Code | `~/.claude/skills/implement-ticket/SKILL.md` |
| Codex | `~/.codex/skills/implement-ticket/SKILL.md` |
| OpenCode | `~/.config/opencode/skill/implement-ticket/SKILL.md` |
| Cursor | `~/.cursor/skills/implement-ticket/SKILL.md` |

Then run `/implement-ticket PROJ-1234` from any repo.

## No configuration required

The plugin does not require `.env`, `CLAUDE.md`, `workspace.yaml`, or any other config file, and behavior is the same when they're missing. Everything it needs is discovered from the repo, and it interviews you only for what the repo can't answer:

| The repo answers | You answer when it can't |
|---|---|
| Validation and test commands (Makefile, CI, package.json) | "How should I validate changes here?" |
| Commit format (last 15 commits) | "I'll follow this format — correct?" |
| Branch naming, fork remote | "Where should I push — fork or upstream?" |
| — | Jira project key (for bare ticket numbers) and ticket content (if no Jira access) |

Nothing is ever invented: if the repo is silent on a point, the skill asks rather than guesses.

## Jira access

Tried in order — MCP servers and other methods are never used:

1. **jira-cli** (`jira`) — [ankitpokhrel/jira-cli](https://github.com/ankitpokhrel/jira-cli)
2. **Atlassian CLI** (`acli`) — https://developer.atlassian.com/cloud/acli/guides/install-acli/
3. **Paste** — you paste the ticket summary and description

## Works best with

- GitHub CLI (`gh`) for PR creation
- A team workspace repo (see the [team-workspace-template](../team-workspace-template/)) for shared system docs, commit rules, and a `/setup` skill that interviews the team and writes the config
