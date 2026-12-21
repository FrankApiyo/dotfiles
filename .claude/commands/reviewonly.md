---
description: Review one or more PRs with the same lenses as /reviewloop, and report the findings without fixing anything
argument-hint: "[PR number(s) or URL(s) — defaults to the current branch's PR]"
---

# Review Only

Targets: $ARGUMENTS

This is `/reviewloop` without the fixing. Do not edit files, commit, push or
post PR comments. Reviewers and lens agents are read-only too: tell each one so.

If no target is given, use the PR for the current branch (`gh pr view`). If
there is no PR, review the current branch against its base
(`git diff <base>...HEAD`). If several PRs are given, review each one in turn;
a stacked PR's issues belong to whichever PR owns that code.

## 1. Establish the scope

For each PR:
- `gh pr view <n> --json title,body,baseRefName,headRefName,files`
- `gh pr diff <n>`. Read the head with `git show <ref>:<path>` or a
  `gh pr checkout` only if the working tree is clean; never discard local work
- Note the PR's stated purpose. Mark findings outside it as out of scope

## 2. Detect the stack

Read the manifests and config the repo actually has (`package.json`,
`pyproject.toml`, `go.mod`, `pom.xml`, `Cargo.toml`, framework configs,
`CLAUDE.md`, lint/test configs) and list the languages, frameworks, database
and test tooling in play. This decides which reviewers and skills apply.

## 3. Review

Run one full review with the `lens-review` skill
(`~/.claude/skills/lens-review/SKILL.md`). Do its "Strategize first" step:
learn the reviewers' comment shapes, list earlier fixes, find the callers, and
find what CI cannot check. Write its shared brief in the scratchpad.

Always run the review with subagents. Never review the diff inline, not even
a small one. Start one read-only subagent for each lens, each over the WHOLE
diff, with a coverage table and proven findings:

1. Inputs, conversions and comparisons
2. Secrets
3. Tests and code quality, with mutants (mutate in a scratch copy or revert
   each mutant immediately; leave the tree as you found it)
4. Docs against the code and the external systems
5. State, cache, time and hooks

Also start two focused read-only reviewers, as `lens-review` describes:

- a **security reviewer**: authentication and authorization bypasses,
  injection, CSRF, SSRF, open redirects, cookies, crypto, secrets in URLs and
  logs, and the OWASP Top 10, each with a proven attack scenario;
- an **edge-case reviewer**: empty, `None`, zero, negative, boundaries, wrong
  types, Unicode, whitespace, duplicates, concurrency, retries, outages and the
  upgrade path, each with the input that breaks the code.

Keep about 4–5 agents running at once: wave 1 is lenses 1 to 4 and the
security reviewer; wave 2 is lens 5 and the edge-case reviewer.

Give each agent the stack-specific skills and agent types that fit its
question, such as **python-reviewer**, **security-reviewer**,
`django-security`, **database-reviewer**, `vercel:react-best-practices` or
`code-smell-review`. They help an agent; they do not replace its lens.

**Finding categories.** Every reviewer, including the synthesis reviewer,
puts each finding in one of three categories:

- **Blocking**: a defect that this change introduces or makes worse, or an
  acceptance criterion of the PR (its stated purpose, its docs, its tests)
  that is not met. It blocks the merge.
- **Follow-up**: a defect that already exists without this change and that
  the review found. It does not block the PR. The report keeps it, with a
  suggested home: an open PR or issue, or a new one.
- **Optional**: an improvement that blocks nothing: style, naming, a small
  refactor, an extra test for code that already works.

The category is separate from the severity: a HIGH pre-existing defect is a
HIGH Follow-up, and a LOW defect that the PR adds is a LOW Blocking finding.

Then start the **synthesis reviewer** (wave 3), with all the reports. It
verifies each candidate against the current code and diff. It removes
duplicates, unsupported claims and personal preferences. It compares each
verified finding with the existing GitHub feedback on the PR, and matches the
actual defect, impact and remedy, not only the wording or the line number. It
keeps an uncertain match as a new finding with `reported_in` empty. It marks a
finding as already reported only when active feedback describes the same
continuing issue, and puts the exact comment URL in `reported_in`. It also reads the
comments that the user's account and earlier rounds already posted: a finding
that one of them already raised or answered is not reported as new, and its
URL goes in `posted_in`. It also
checks that the work of this PR is not done in another PR: it reads the other
open PRs in the repo and, for a stack, the PRs above and below this one. For
each change in this PR and each proposed fix, it looks for the same function,
bug fix, setting, test or docs section in another PR, and matches the intent,
not only the file name. It reports each overlap with the other PR's number and
an exact link, and says which PR should own the work. A fix that another PR
already makes is not done again here. It also decides, for each verified
finding, whether it is **core** to this PR: this PR causes it or makes it
worse, the PR's purpose, docs or tests depend on it, or it blocks the merge.
Any other finding is not core and can be addressed in another PR; it names the
target: an open PR that covers it, or a new follow-up PR.

From the synthesis list, make one list with severity (CRITICAL / HIGH /
MEDIUM / LOW), file:line, a concrete failure scenario, `reported_in` and
`overlaps_with`. Raise each overlap in the report, with the PR that should own
the work.
Verify each finding against the code yourself before you accept it. Drop
anything that does not hold up, and say why.

## 4. Report

Per PR, most severe first:
- Each finding: severity, file:line, the defect, the failure scenario, and a
  suggested fix in one or two lines
- Findings rejected during verification, with the reason
- Findings that are not core to this PR, each with the target PR (an open PR
  or a new follow-up PR) and why it is not core
- Out-of-scope findings, to raise in a separate PR
- What CI cannot check, and whether the review covered it

Then ask whether to fix the findings (with `/reviewloop`), post them as PR
review comments, or leave them.
To post them, use the `post-review` skill: one GitHub review with inline
comments, never one long PR comment.
