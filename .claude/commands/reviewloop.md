---
description: Review one or more PRs, fix every MEDIUM+ finding, and repeat until a full review comes back clean
argument-hint: "[PR number(s) or URL(s) — defaults to the current branch's PR]"
---

# Review Loop

Targets: $ARGUMENTS

If no target is given, use the PR for the current branch (`gh pr view`). If
there is no PR, review the current branch against its base
(`git diff <base>...HEAD`). If several PRs are given, run the loop for each
one in turn; a stacked PR's issues belong to whichever PR owns that code.

## 1. Establish the scope

For each PR:
- `gh pr view <n> --json title,body,baseRefName,headRefName,files`
- `gh pr diff <n>` and check out its head branch
- Note the PR's stated purpose. Findings outside that purpose are raised, not
  fixed (see PR Scope in the git-workflow rules)

## 2. Detect the stack

Read the manifests and config the repo actually has (`package.json`,
`pyproject.toml`, `go.mod`, `pom.xml`, `Cargo.toml`, framework configs,
`CLAUDE.md`, lint/test configs) and list the languages, frameworks, database
and test tooling in play. This decides which reviewers and skills apply.

## 3. Review

Run the review with the `lens-review` skill (`~/.claude/skills/lens-review/SKILL.md`).
In the first round, do its "Strategize first" step: learn the reviewers'
comment shapes, list the earlier fixes, find the callers, and find what CI
cannot check. Write its shared brief in the scratchpad, and update it in each
round (new heads, the last triage file). Then run its lenses in parallel, each
over the WHOLE diff, with a coverage table and proven findings:

1. Inputs, conversions and comparisons
2. Secrets
3. Tests and code quality, with mutants
4. Docs against the code and the external systems
5. State, cache, time and hooks, as a second wave when it applies

Give each lens the stack-specific skills and agents that fit its question, such as
**python-reviewer**, `django-security`, **database-reviewer**,
`vercel:react-best-practices` or `code-smell-review`. They help a lens; they do
not replace it. When CI cannot check something, also run the end-to-end agent
that `lens-review` describes.

Collect all findings into one list with severity (CRITICAL / HIGH / MEDIUM /
LOW), file:line, and a concrete failure scenario. Verify each finding against
the code before accepting it; drop anything that doesn't hold up, and say why.
Deduplicate findings reported by more than one reviewer.

## 4. Fix

Fix every CRITICAL, HIGH, and MEDIUM finding that is in scope:
- Use the `superpowers:receiving-code-review` discipline: push back on wrong
  findings instead of applying them
- Bug fixes get a failing test first (TDD rules)
- Keep fixes minimal and inside the PR's purpose
- Run the relevant tests and linters; start long suites in the background
- Commit with the title-only format, e.g. `fix: address review round N`

Fix a LOW finding only if the fix is small and in scope, and it cannot cause a HIGH issue. List every other LOW finding in the report, and do not fix it.

## 5. Repeat

Go back to step 3 and review the *whole* PR again, not only the fixes —
fixes introduce new issues. Stop when a full round finds no in-scope MEDIUM
or higher issues.

Guardrails:
- If the same finding survives two fix attempts, or a round's findings are
  only churn from the previous round's fixes, stop and ask me
- Stop after 5 rounds regardless and report what remains
- Do not push or post PR comments without asking, unless I said to in the
  arguments

## 6. Report

Per PR, a short summary:
- Rounds run, and findings fixed per round by severity
- Findings rejected, with the reason
- Out-of-scope findings raised for a separate PR
- Remaining LOW findings
- Final test/lint status, with the command output that shows it
