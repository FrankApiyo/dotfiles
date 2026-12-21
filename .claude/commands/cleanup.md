---
description: Clean up a PR's title, description and code comments with the unslop skill, fit the description to the repo's PR template, consolidate its commits, and check that its tests are needed
argument-hint: "[PR number(s) or URL(s), defaults to the current branch's PR; add 'apply' to push and post without asking]"
---

# Cleanup

Targets: $ARGUMENTS

If no PR is given, use the current branch's PR (`gh pr view`). If there is no
PR, stop and say so. If several PRs are given, run every step for each one in
turn.

Invoke the `unslop` skill first and apply its rules to all three kinds of text
below. Write all of it in ASD-STE100 Simplified Technical English, as the
skill's STE section sets out: sentence length limits, one topic for each
sentence, no "-ing" verb forms, and noun clusters of three words or fewer.
This command only changes wording. It never changes behaviour. The test check
in step 6 only reports.

The same rules apply when the target is a document, such as a guide or a PDF
built from a source file, and not a PR. Edit the source, rebuild the output,
and check the rebuilt output.

## 1. Gather

- `gh pr view <n> --json title,body,baseRefName,headRefName,url,isCrossRepository`
- `gh pr diff <n>`
- `gh repo view --json visibility,nameWithOwner`

Comment edits need the PR's head branch checked out. If the working tree has
uncommitted changes, or the current directory is not a checkout of the PR's
repo, ask me what to do and do not search for another checkout. Title and
description edits work without a checkout.

## 2. Find the template

Read from the base branch, not the working tree, so the PR's own changes do
not count. Check these paths in order, matching names case-insensitively:

1. `.github/PULL_REQUEST_TEMPLATE.md`
2. `.github/PULL_REQUEST_TEMPLATE/` (any file inside)
3. `PULL_REQUEST_TEMPLATE.md`
4. `docs/PULL_REQUEST_TEMPLATE.md`
5. The same paths in the owner's `.github` repo, which GitHub uses as the
   default for repos with no template of their own

If a directory holds several templates, pick the one that fits the change and
name it in the report. If none fits, ask me. If no template exists, say so and
use a few plain sentences.

## 3. Rewrite the description

With a template:
- Keep its headings, in its order, and fill each one briefly
- Write "N/A" under a section that does not apply instead of deleting it
- Remove the template's instructional HTML comments once the section is filled
- Tick a checkbox only if you have evidence it is true. Leave the rest unticked
  and list them in the report

Cut anything a reader learns from the diff:
- Lists of changed files, functions or classes
- Walkthroughs of what the code does, line by line or file by file
- Restatements of the title
- Claims with no evidence, such as "improves maintainability"

Keep what the diff cannot show:
- Why the change exists and what problem it solves
- Decisions and trade-offs, and the alternatives rejected
- Rollout steps, migrations, config changes and breaking changes
- Test evidence, including what was run and what was not
- Screenshots, links and closing keywords such as `Closes #123`, unchanged

Also:
- Remove any AI attribution, such as `Generated with Claude Code` lines
- In a public repo, remove any mention of a private repo, private project or
  internal tracker, and restate the context in self-contained terms

Do not invent a reason the existing text and the code do not support. If the
"why" is missing and you cannot tell what it is, ask me.

## 4. Rewrite the title

Always use a conventional title: `<type>: <description>`, with feat, fix,
refactor, docs, test, chore, perf or ci, and a lowercase description in the
imperative that states what the PR changes. Use this format even when the
repo's contributing guide asks for another style, unless a CI check rejects
it; then tell me.

The squash commit's subject is the title plus ` (#<number>)`. Keep that whole
subject within the repo's subject limit: read it from `.gitlint`
(`title-max-length`), a commitlint config or the contributing guide. With no
limit, keep the title under about 70 characters.

## 5. Clean the code comments

Only touch comments and docstrings on lines this PR adds or changes. Report
weak comments elsewhere and leave them, even in a file the PR already touches.

Delete a comment that:
- Narrates what the next line does or restates the name or signature
- Explains a past change ("this used to...", "now uses...", "no longer...")
- Refers to the work itself ("added for this PR", "per review", "as discussed")
- Defends a line nobody would plausibly change
- Repeats a rationale another comment already gives

Keep a comment, tightened with `unslop`, that states what the code cannot:
- A non-obvious constraint, workaround or "why" decision
- Something a reader might do, such as enable a setting or reorder a list

Also replace client vocabulary in comments on shared code with "a client", "the
caller" or the route name, as the coding-style rules require.

Never remove these:
- Lint and type suppressions (`# noqa`, `// eslint-disable`, `# type: ignore`)
- License headers, shebangs, encoding lines and build or codegen directives
- Docstrings a tool consumes, such as OpenAPI, doctest or CLI help text
- A docstring that is a function's only body, unless you add `pass` or `...`
- `TODO` or `FIXME` comments that link an issue

Then check the result:
- `git diff` shows only comment and docstring changes. Revert anything else
- Run the formatter and linter on the changed files if the repo has them. If a
  formatter rewrites unrelated lines, keep those out of this commit
- Do not run test suites, because comment changes cannot fail them. The
  exception is doctests or anything else that reads the edited docstrings

Commit with a title-only message and no attribution, such as
`docs: tighten code comments`. Skip the commit if nothing changed.

## 6. Check the tests

List every test the PR adds and every block of assertions it adds to an existing
test. Decide whether each one is needed. A test is needed if a real defect in
this PR's code would get through without it and no other test would catch it.

Flag a test for removal if it:
- Repeats a check another test makes on the same code path
- Asserts framework or library behaviour instead of this repo's code
- Covers a path with no production caller, and say whether that code should go too
- Still passes when the code it covers is broken
- Has setup that another open or merged PR makes unnecessary

To settle a doubtful test, break the code it covers and run only that test. Never
run a test suite. Say which verdicts come from breaking the code and which come
from reading it.

This step only reports. Do not change or delete a test until I approve it.

When I approve the changes, make only the changes that a later review cannot
argue to undo:

- Duplicates: remove a test only after you break the code and another test
  still fails. Then a review cannot say that coverage was lost.
- Library-behaviour tests: remove one only if the library or dependency tests
  the same behaviour itself.
- Doubtful tests: prove each one by breaking the code. Fix the test if it can
  catch the bug, and remove it only if it cannot.
- Weak tests: strengthen them. A review does not undo stronger asserts.
- subTest merges and query-count tests: keep them as they are, because a
  review can go either way on them.

## 7. Consolidate the commits

Squash the PR's commits into one, or a few when the split helps a reader (for
example the tests, then the fix). Review rounds, fixups and "address review"
commits never stay as separate commits.

- Skip this if the PR is approved (`gh pr view <n> --json reviewDecision`) or
  holds commits by someone else, and say why in the report
- Keep the base: squash onto `git merge-base <base> HEAD`, don't rebase
- Note the old head SHA first. Afterwards `git diff <old-head> HEAD` must be
  empty, so the tree is unchanged
- Each commit gets a title-only message in the repo's format, signed, with no
  attribution
- Publishing this needs a force push. Use
  `git push --force-with-lease=<branch>:<old-head>`, never a bare `--force`

## 8. Publish

Show me the old and new title, the new description, the comment changes and
the consolidated commit list, then ask before pushing or editing the PR. If the
arguments include `apply`, skip the question.

Pass the description through a file in the scratchpad so its formatting
survives, and delete the file afterwards:

```
gh pr edit <n> --title "<title>" --body-file <file>
```

## 9. Report

Per PR, in a few lines:
- The template used, or that none exists
- What changed in the title and description, and how many comments were deleted
  or tightened
- Checkboxes left unticked and weak comments left outside the PR's lines
- Tests flagged for removal, with the reason and how each verdict was reached
- The consolidated commits, or why consolidation was skipped
- Whether the commits were pushed and the PR was edited
