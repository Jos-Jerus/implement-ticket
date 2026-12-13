---
name: implement-ticket
description: |
  End-to-end Jira ticket implementation workflow. Discovers the target git
  repo, the validation command, and the commit format from the repo itself
  (Makefile, CI config, git history) and interviews the user only for what
  cannot be detected. Reads the ticket, plans, implements, tests, validates,
  commits, pushes, and opens a draft PR.
  Triggered by: 'implement-ticket', 'implement ticket', 'fix ticket',
  'work on ticket', or any message indicating intent to implement a Jira issue.
user_invocable: true
metadata:
  version: "1.2.0"
---

# Implement Ticket

Takes a Jira ticket from backlog to draft PR. No config file is required: `.env`, `CLAUDE.md`, and `workspace.yaml` may not exist. The skill inspects the repo to learn how it is validated and how commits are formatted, and asks you only when the repo cannot answer.

---

## Step 1: Get the ticket ID

If the user provided a ticket ID (e.g., `PROJ-1234` or just `1234`), use it.

Normalize the input:
- Full key (`PROJ-1234`) → project key is `PROJ`.
- Bare number (`1234`) → the project key is unknown; ask the user for it (a bare number alone is never enough).
- Full URL → extract the key, and note the Jira instance from the URL.

If no ticket was named, ask:
```
Which Jira ticket should I work on?
```

## Step 2: Read the ticket

Try these in order, stop at the first that works. Never use MCP servers or other methods:

### Method A: jira-cli (`jira`)

Preferred. jira-cli is [ankitpokhrel/jira-cli](https://github.com/ankitpokhrel/jira-cli), installed as `jira`.

```bash
# Details plus recent comments
jira issue view PROJ-1234 --comments 5
```

Always read comments: they hold clarifications, scope changes, and implementation hints. Add `--plain` if the output formatting gets in the way.

### Method B: Atlassian CLI (`acli`)

```bash
acli jira workitem view PROJ-1234
acli jira workitem comment list --key PROJ-1234
```

### Method C: Ask the user

No CLI works? Do not guess. Ask:

```
I can't access Jira from here. Paste the ticket summary, description,
and any important comments, and I'll work from that.
```

## Step 3: Confirm and transition

Show the user what you found:

```
Ticket:  PROJ-1234
Summary: {summary}
Type:    {type} | Priority: {priority}
Status:  {status}

Description:
{description}

Key points from comments:
{highlights, or "none"}
```

Ask: `Ready to proceed with implementation?` Wait for confirmation.

Once confirmed, transition the ticket. Try jira-cli first, then acli:

```bash
jira issue move PROJ-1234 "In Progress"    # jira-cli (preferred)
acli jira workitem transition PROJ-1234 "In Progress"   # fallback
```

If the transition fails (unknown state name, no CLI, no permission), tell the user to move it manually and continue. Never block on this.

## Step 4: Identify the target repo

In order:

1. If the user named a repo or local path, use it.
2. If the current working directory is a git repo whose name or recent commits match the ticket, propose it and confirm.
3. Otherwise ask:
   ```
   Which git repo does this ticket belong to? (local path or org/repo)
   ```

Once you have a name:

- Look for a local clone first: common work directories, `find . -maxdepth 3 -type d -name {repo}`. Ask before scanning broadly.
- No clone? Ask the user for the clone URL and clone it.
- Record the remotes: `git remote -v`. Note the upstream org and whether a fork remote exists.

Confirm with the user before proceeding:
```
Working in: {path to repo}
Upstream:   {org/repo}
Fork:       {fork remote or "none found"}
```

## Step 5: Learn the repo's conventions

This step replaces configuration. Run these and read the output:

```bash
# What build targets exist?
make help 2>/dev/null || grep -E '^[a-zA-Z0-9_-]+:' Makefile 2>/dev/null

# What does CI run?
ls .github/workflows .gitlab-ci.yml 2>/dev/null

# JS projects: what scripts exist?
cat package.json 2>/dev/null

# How do commits look?
git log --oneline -15
git log -10 --format='%s%n%b%n---'

# How are branches named?
git branch -a --sort=-committerdate | head -10
```

Interpret what you found:

**Validation command.** Pick the first that exists:
1. A Makefile target named `validate-all`, `validate`, `check`, or `verify`
2. What CI runs (the lint/test steps in the workflow files)
3. `package.json` scripts (`test`, `lint`)
4. Ask: `How should I validate changes in this repo?`

**Test command.** Same order: a `test`/`unit-test` Makefile target, then CI test steps, then ask.

**Commit format.** Read the git log and detect, in this priority:
1. Ticket prefix pattern in subjects (e.g., `PROJ-123 | feat: ...`) — including the separator (` | `, `: `, ` - `)
2. Conventional Commit types (`feat:`, `fix:`, `chore:`...) or other prefixes (`CA-1234:`, plain descriptions)
3. Trailers in bodies: `Signed-off-by` (DCO, use `git commit -s`), `Co-Authored-By`

If history is mixed, sparse, or inconsistent, show the user two or three recent commits and ask:
```
I'll follow this commit format:
{sample}
Correct, or should it be different?
```

**Branch naming.** From recent branches: ticket-number branches (`PROJ-1234`), `feature/...`, `fix/...`. If unclear, ask.

**Push target.** From `git remote -v`: if a fork remote exists use it; otherwise ask:
```
Where should I push the branch — your fork or directly to the upstream repo?
```

Summarize the discovered conventions for the user before planning:
```
Conventions detected in {repo}:
- Validation: {command}
- Tests:      {command}
- Commit:     {format example}
- Branch:     {pattern}
- Push to:    {remote}
```

## Step 6: Plan

Use `EnterPlanMode`:

1. Read the relevant files (typically 2-5).
2. Design the solution: what files change, what gets added or modified.
3. Consider testing: what tests exist, what new tests are needed.
4. Write a step-by-step plan with file paths and verification steps.

Use `ExitPlanMode` to present the plan. **Wait for approval before implementing.**

## Step 7: Implement

Work through the approved plan:
- Follow existing code patterns in the repo.
- Add error handling where appropriate.
- Use meaningful names, keep functions focused.

## Step 8: Test

1. Run the existing suite with the discovered test command; fix anything already broken only if your change requires it.
2. Add or update tests for the change:
   - New function → new test
   - Modified function → update existing cases
   - Bug fix → regression test
   - Refactor → existing tests pass unchanged
3. Run the full suite again until green.

## Step 9: Validate

Run the discovered validation command. Fix any failures and iterate until it passes.

If validation tools auto-fixed things (formatting, generated files), commit those separately before the main commit.

## Step 10: Commit

Stage specific files, not `git add .`:

```bash
git status
git add {specific files}
```

Write the commit following the **discovered format** from Step 5. Only if nothing was detected, fall back to Conventional Commits:

```
PROJ-1234 | type: lowercase description

Body explaining what and why.

Co-Authored-By: Claude <noreply@anthropic.com>
```

Use `git commit -s` if the repo history shows DCO sign-offs.

Verify: `git log -1 --pretty=fuller` — format matches history, sign-off present if the repo uses DCO.

## Step 11: Push and open a draft PR

```bash
# Branch from the discovered naming pattern
git checkout -b "PROJ-1234"

# Push to the discovered/confirmed remote
git push -u {remote} "PROJ-1234"
```

Open the PR with `gh` (install https://cli.github.com/ if missing), or give the user a compare URL if `gh` is unavailable:

```bash
gh pr create \
  --draft \
  --base main \
  --title "{following the discovered commit-subject format}" \
  --body "## Summary
- {changes}

## Related issue
Resolves PROJ-1234

## Testing
- {how the changes are covered}"
```

If there is no fork and the user declined pushing upstream, stop here: hand over the branch and let the user push.

## Step 12: Monitor CI and report

```bash
gh pr checks {pr-number}
```

If a check fails: read the logs, fix locally, commit, push, repeat. Only report success when CI is green.

Final report:

```
Implementation complete

Ticket:     PROJ-1234
Repo:       {repo}
Changes:    {summary}
Tests:      {what was added, all passing}
Validation: {command} passed
Commit:     {short hash, format followed}
PR:         {url} (draft, CI green)

Next steps:
1. Review the draft PR
2. Mark it "Ready for review"
```

---

## Interviewing rules

Ask one question at a time, with concrete options when they exist. Never invent:
- a Jira project key
- a validation command
- a commit format
- a push target

Silence from the repo (no Makefile, no CI, no history pattern) means ask the user, not guess. When the repo and the user disagree, the user wins.
