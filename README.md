# implement-ticket

A Claude Code plugin that provides an end-to-end Jira ticket implementation workflow.

## What it does

When you say `/implement-ticket PROJ-1234`, Claude:

1. Reads the Jira ticket (via `acli`, Jira MCP, or REST API)
2. Transitions it to "In Progress"
3. Locates the right repo and loads its system doc
4. Plans the implementation (with your approval)
5. Writes code and tests
6. Runs validation (`make validate-all`)
7. Commits with Conventional Commits + DCO sign-off
8. Pushes to your fork and opens a draft PR
9. Monitors CI until green

## Install

```bash
claude plugin install github:kubev2v/implement-ticket-plugin
```

## Configuration

The plugin reads project-specific values from your project. No configuration is strictly required, but you get the most out of it when your project provides:

### Option A: `workspace.yaml` (recommended)

```yaml
workspace:
  name: "My Project"
  jira_project: "MYPROJ"
  jira_instance: "mycompany.atlassian.net"

  repositories:
    - name: "org/my-service"
      source: github
      description: "Backend service"
      tags: [default, backend]
```

### Option B: `.env` file

```bash
WORK_DIRECTORY=work
FORK_REMOTE_LOCAL_NAME=fork
GITHUB_USERNAME=myusername
ATLASSIAN_SITE=mycompany.atlassian.net
```

### Option C: `CLAUDE.md` mentions

The plugin scans your `CLAUDE.md` for Jira project keys and repo mappings. If it finds a table routing systems to repos, it uses that.

### Option D: Nothing

The plugin asks you for the Jira project key on first use and reads git remotes to figure out the rest.

## Jira access

The plugin tries these methods in order:

1. **Atlassian CLI** (`acli`) — preferred, install from https://developer.atlassian.com/cloud/acli/
2. **Jira MCP server** — if `mcp__atlassian__*` tools are available
3. **REST API via curl** — needs `ATLASSIAN_EMAIL` and `ATLASSIAN_API_TOKEN` in `.env`

## Commit format

If your project has `skills/rules/commit-format/SKILL.md`, the plugin follows it. Otherwise it uses Conventional Commits with DCO sign-off.

## Works best with

- A team workspace repo (see [team-workspace-template](../team-workspace-template/)) that provides system docs, commit rules, and integration setup
- CodeGraph indexing for fast symbol lookup
- GitHub CLI (`gh`) for PR creation
