---
name: implement-ticket
description: |
  End-to-end Jira ticket implementation workflow. Reads a Jira ticket, plans
  the implementation, writes code and tests, validates, commits with
  Conventional Commits + DCO, pushes to a fork, and opens a draft PR.
  Triggered by: 'implement-ticket', 'implement ticket', 'fix ticket',
  'work on ticket', or any message indicating intent to implement a Jira issue.
user_invocable: true
metadata:
  version: "1.0.0"
---

# Implement Ticket

End-to-end implementation workflow: understand ticket, plan, implement, test, validate, commit, open PR.

## Configuration

This skill reads project-specific values from the project's `CLAUDE.md` or a `workspace.yaml` file at the repo root. If those files are missing, it falls back to sensible defaults or asks the user.

**Values the skill looks for (and their defaults):**

| Setting | Where to define it | Default |
|---------|-------------------|---------|
| Jira project key | `workspace.yaml` → `workspace.jira_project` or `CLAUDE.md` | Asks user |
| Jira instance | `workspace.yaml` → `workspace.jira_instance` or env `ATLASSIAN_SITE` | `redhat.atlassian.net` |
| Git org | `workspace.yaml` → `workspace.repositories[].name` | Reads from `git remote -v` |
| Validation command | System doc or `CLAUDE.md` | `make validate-all`, fallback `make test` |
| Commit format | `skills/rules/commit-format/SKILL.md` or `CLAUDE.md` | Conventional Commits + DCO |
| Fork remote name | `.env` → `FORK_REMOTE_LOCAL_NAME` | `fork` or `origin` |
| Work directory | `.env` → `WORK_DIRECTORY` | `work` |

---

## Step 1: Get ticket ID

If the user provided a ticket ID (e.g., `PROJ-1234` or just `1234`), use it.

Otherwise, ask:
```
Which Jira ticket should I work on? (e.g., PROJ-1234 or just 1234)
```

Normalize the input:
- If just numbers, look up the Jira project key from `workspace.yaml` (`workspace.jira_project`) or ask the user for the project prefix.
- Accept full URL format: extract the ticket ID from `https://{instance}/browse/PROJ-1234`.

---

## Step 2: Read ticket

Try these methods in order:

### Method A: Atlassian CLI (preferred)

```bash
acli jira workitem view PROJ-1234
acli jira workitem comment list --key PROJ-1234
```

Always read comments. They often contain clarifications, implementation hints, links to related code, or updated scope.

### Method B: Jira MCP

Use `mcp__atlassian__getJiraIssue` with the ticket key.

### Method C: Jira REST via curl

```bash
source .env 2>/dev/null
curl -s -u "$ATLASSIAN_EMAIL:$ATLASSIAN_API_TOKEN" \
  "https://${ATLASSIAN_SITE:-redhat.atlassian.net}/rest/api/3/issue/PROJ-1234"
```

### Method D: Error

If all methods fail:
```
Could not read Jira ticket. Please ensure one of:
- Atlassian CLI is installed (acli)
- Jira MCP server is configured
- ATLASSIAN_EMAIL and ATLASSIAN_API_TOKEN are set in .env
```

---

## Step 3: Display ticket summary

Show the user what you found:

```
Ticket: PROJ-1234
Summary: {summary}
Type: {type} | Priority: {priority}
Status: {status}

Description:
{description or "No description provided"}
```

Ask: `Ready to proceed with implementation?`

Wait for confirmation.

### Update Jira status

Once confirmed, transition the ticket to "In Progress":

```bash
acli jira workitem transition PROJ-1234 "In Progress"
```

If `acli` is not available, try `mcp__atlassian__transitionJiraIssue` or notify the user to update manually.

---

## Step 4: Locate repository

### Find the right repo

Determine which repository to work in from the ticket's components, description, or labels. If the project has a `workspace.yaml` with a repository list, match the ticket to the right repo.

If the project has system docs (e.g., `skills/knowledge/repo-intro/*/SKILL.md`), load the matching doc for architecture context.

### Check WORK_DIRECTORY

```bash
grep "^WORK_DIRECTORY=" .env 2>/dev/null || echo "WORK_DIRECTORY=work"
```

Navigate to the repo under that directory.

### Clone if needed

If the repo isn't cloned yet, check for a Makefile clone target (`make clone-repos`) or clone manually.

---

## Step 5: Load context

1. **Read the system doc** if one exists for this repo (e.g., `skills/knowledge/repo-intro/{repo}/SKILL.md`).
2. **Read the commit format rules** if they exist (`skills/rules/commit-format/SKILL.md`).
3. **Scan file structure** to understand layout.
4. **Check recent commits** (`git log --oneline -10`) to see what's been worked on.
5. **Search for related code** using keywords from the ticket.

---

## Step 6: Create implementation plan

Use `EnterPlanMode` to structure your approach:

1. Understand the current code (read relevant files).
2. Design the solution (what files change, what functions are added/modified).
3. Consider testing (what tests exist, what new tests are needed).
4. Write the plan with file paths and verification steps.

Use `ExitPlanMode` to present the plan. Wait for user approval before implementing.

---

## Step 7: Implement

Once the plan is approved:

1. Navigate to the repository.
2. Work through each step in the plan.
3. Follow existing code patterns and conventions.
4. Add error handling where appropriate.
5. Use meaningful names.

---

## Step 8: Test

1. Run existing tests to make sure they still pass.
2. Write new tests for new or changed behavior:
   - New function: needs a test.
   - Modified function: update existing tests or add new cases.
   - Bug fix: add a regression test.
   - Refactor: existing tests should pass as-is.
3. Run the full test suite: `make test` or the project's equivalent.

---

## Step 9: Validate

Run the project's validation command:

```bash
make validate-all
```

If that target doesn't exist, try `make lint && make test`, or whatever the system doc specifies.

Fix any failures. If validation tools auto-fix things (formatting, generated files), commit those fixes separately before the main commit.

---

## Step 10: Commit

### Stage changes

```bash
git status
git add {specific files}
```

Avoid `git add .` or `git add -A` unless you're certain nothing unexpected is staged.

### Write commit message

If the project has commit format rules (e.g., `skills/rules/commit-format/SKILL.md`), follow them exactly.

Otherwise, use Conventional Commits:

```
[PROJ-1234 |] type: description

Body explaining what and why.

Co-Authored-By: Claude <noreply@anthropic.com>
Signed-off-by: Your Name <your-email@example.com>
```

**Types:** `feat`, `fix`, `chore`, `docs`, `refactor`, `test`, `ci`, `perf`, `style`, `build`

Always use `git commit -s` for DCO sign-off.

---

## Step 11: Push and open PR

### Create feature branch

```bash
git checkout -b "PROJ-1234"
```

### Find fork remote

```bash
# Check .env for fork remote name
FORK_REMOTE=$(grep "^FORK_REMOTE_LOCAL_NAME=" .env 2>/dev/null | cut -d= -f2)
FORK_REMOTE=${FORK_REMOTE:-fork}

git remote -v | grep "$FORK_REMOTE"
```

### Push and open draft PR

```bash
git push -u "$FORK_REMOTE" "PROJ-1234"

# Determine upstream org/repo from git remote
UPSTREAM=$(git remote get-url upstream 2>/dev/null || git remote get-url origin)

gh pr create \
  --draft \
  --base main \
  --title "PROJ-1234 | type: brief summary" \
  --body "## Summary
- Description of changes

## Related Issue
Resolves PROJ-1234

## Testing
- Test scenarios covered
"
```

### Monitor CI

After creating the PR, monitor CI checks:

```bash
gh pr checks {pr-number}
```

If a check fails, fix the issue, commit, push, and continue monitoring.

---

## Step 12: Final summary

Report to the user:

```
Implementation complete

Ticket: PROJ-1234
Changes: {summary of changes}
Tests: {count} new/updated tests, all passing
Validation: make validate-all passed
PR: {pr-url}

Next steps:
1. Review the draft PR
2. Mark as "Ready for Review" when satisfied
```

---

## Troubleshooting

| Problem | Solution |
|---------|----------|
| `acli` not found | Install: https://developer.atlassian.com/cloud/acli/guides/install-acli/ |
| `gh` not found | Install: https://cli.github.com/ |
| No fork remote | Ask user for their GitHub username, add remote |
| `make validate-all` fails | Try `make lint && make test`, or check repo's Makefile |
| Tests failing | Read the error, check the failing test, debug, fix |
