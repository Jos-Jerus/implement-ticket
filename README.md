# implement-ticket

A Claude Code plugin that takes a Jira ticket from backlog to draft PR.

## What it does

When you say `/implement-ticket PROJ-1234`, Claude:

1. Reads the Jira ticket (via `acli`, Jira MCP, or pasted by you)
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

```bash
claude plugin install github:kubev2v/implement-ticket-plugin
```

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

Tried in order:

1. **Atlassian CLI** (`acli`) — https://developer.atlassian.com/cloud/acli/guides/install-acli/
2. **Jira MCP server** — if `mcp__atlassian__*` tools are available
3. **Paste** — you paste the ticket summary and description

## Works best with

- GitHub CLI (`gh`) for PR creation
- A team workspace repo (see the [team-workspace-template](../team-workspace-template/)) for shared system docs, commit rules, and a `/setup` skill that interviews the team and writes the config
