---
name: lens-review
description: Use when reviewing a PR (or a reviewloop round) before asking human reviewers for a review or re-review, so they find nothing new. Always runs subagents - one per lens over the WHOLE diff (inputs, secrets, tests/quality, docs, state), a security reviewer and an edge-case reviewer, each with a coverage table and proven findings - then a synthesis reviewer that verifies, deduplicates, matches the findings against existing GitHub feedback, and checks that no other PR does the same work.
---

# Lens review

A lens review checks the whole diff once for each kind of problem. A reviewer who looks for everything at once misses things. A lens that covers every file for one question misses less.

## 1. Strategize first

Before you start any agent:

1. **Learn the human reviewers.** Read every comment that they posted on this PR. Also read the comments on their last few PRs in this repo:
   ```
   gh api repos/<o>/<r>/pulls/<n>/comments --paginate --jq '.[] | select(.in_reply_to_id==null) | "- \(.user.login) \(.path): \(.body)"'
   gh api repos/<o>/<r>/pulls/<n>/reviews --paginate --jq '.[] | select(.body!="") | "- \(.user.login): \(.body)"'
   ```
   Group the comments into *shapes*: the kinds of problem each reviewer raises. Check memory for a reviewer-habits note, and update it.
2. **List the earlier fixes.** Every fix from an earlier round is open to challenge. A fix can be wrong, partial, or missing on sibling code.
3. **Find the callers.** List the downstream repos or modules that import the changed code. They are part of the review.
4. **List the risk areas of the code**, not only the reviewers' past shapes. Past shapes find more of the same. A new review raises new kinds of problem. Look for: transactions and rollbacks, time precision and boundaries, URL composition, the URL shapes that each redaction helper must handle, and tests that change shared services.
5. **Find what CI cannot check.** For example, a real identity provider, a browser flow, or a shared cache. Plan an end-to-end run for these, if a local stack exists.

## 2. Write one shared brief

Save the brief in the scratchpad. It holds:

- **Targets:** the checkouts, branches, heads, and the diff command (`git diff origin/<base>...HEAD`). Give reviewers the diff, never a list of functions, and never your own verdicts. Never mark the PR's own code "out of scope".
- **The reviewers' shapes and habits**, from step 1, with examples.
- **The risk areas**, from step 1.
- **The earlier triage file**, if any. A skipped finding can come back only with new evidence.
- **The method:**
  - Trace each input or decision point from start to end: validation, builder, handler, storage, and caller.
  - Check each item twice: first read the code, then run a small snippet that proves it.
  - For each fix, name the sibling code that must follow the same rule.
  - For each earlier fix, test the nearby values: float or int, the boundary, negative, empty, and the other shapes of the same value. A fix tested only with the example that caused it is not proven.
  - For each recommendation in the PR's docs, trace the setting through every code path that reads it, old code included. If the docs recommend a setting that old code breaks, the issue belongs to the PR.
  - Before you report a missing test, search every test module for the function, and run the module that tests it.
- **The output:**
  1. A coverage table, with one row for each file and function and a verdict for each. Without it, "checked and clean" looks the same as "not checked". "Not checked" is not a verdict: if the agent runs out of budget, it lists the rows that it did not do.
  2. The findings. Each one has an ID, a severity, a confidence, file:line, the scenario, the reproduction, the smallest fix, the sibling code, and whether the reviewer raised this shape before.
  3. The pre-existing items, apart from the rest. Check them against the base branch.
- **Severity:**
  - HIGH: a leak, a bypass, or a documented setup that does not work.
  - MEDIUM: a 500 or a failure for a plausible input, or docs that mislead.
  - LOW: an edge case, wording, or a missing test.
- **Rules:**
  - Read only. Test only in a private copy: never run a full suite, and run targeted modules only.
  - No AI attribution.
  - Keep the user's disk and RAM limits.
  - Public-repo text names no private repo or ticket.

## 3. Run the lenses in parallel

Always use subagents for the review. Never review the diff inline, not even a small diff: the coordinator writes the brief, starts the agents, and verifies what they find.

In every round, start one subagent for each of the six lenses below, plus two focused reviewers:

- **Security reviewer.** One agent that looks only for security defects: authentication and authorization bypasses, injection, CSRF and login CSRF, SSRF, open redirects, cookie flags and fixation, unsafe crypto, secrets in URLs and logs, and the OWASP Top 10. Give it the `security-reviewer` agent type or the `django-security` and `security-review` skills, as they fit the stack. Each finding needs an attack scenario that it proved with a run.
- **Edge-case reviewer.** One agent that looks only for edge cases, in every function of the diff: empty, `None`, zero, negative, the boundary and one past it, the maximum, the wrong type, Unicode and invalid bytes, whitespace, duplicates, a very large input, concurrent calls, a retry, an outage of each dependency, and the upgrade path with work in flight. Each finding needs the input that breaks the code and the output of the run that shows it.

These two overlap lenses 1, 2 and 5 on purpose. A second agent with a narrow question finds what a lens misses.

Keep about 4–5 agents running at once. Run them in waves:
- Wave 1: lenses 1 to 4 and the security reviewer.
- Wave 2: lenses 5 and 6, and the edge-case reviewer.
- The synthesis reviewer (section 4) starts with wave 1. Each reviewer writes each proven finding to its own file the moment it proves it, and the synthesis reviewer checks each one as it appears. It does a final pass when all reports are in.

Each lens covers the WHOLE diff, file by file and function by function.

1. **Inputs, conversions and comparisons.** For each setting, parameter, claim, cache value and hook argument, ask:
   - Can a value pass one stage, such as a system check, a builder or a validator, and then fail later?
   - Can it give a 500 where the docs promise a refusal?
   - Is any comparison too loose or too strict? Look at case, whitespace, type, bool against int, float against int, None against "", Unicode, iterators and Mapping subclasses.
   - Does each place that builds a URL handle an existing query, a fragment, a trailing `?` or `&`, and a duplicate parameter?

   Fuzz the shared rule code against each place that uses it.
2. **Secrets and personal data.** List each secret, for example codes, state, verifiers, nonces, client secrets, tokens, grants, session ids and auth headers. For each one, find every path to:
   - error reports: locals, `request.META`, headers, settings, exception text, and the `__cause__` and `__context__` chains;
   - logs, exception messages, URLs, response bodies and headers, cache keys, and Sentry.

   Test every URL shape against every redaction helper and each of its callers: query only, fragment only, query and fragment, percent-encoded, and a credential in the path.

   Prove each path with the framework's real reporter. Also check for over-hiding that removes useful debug data.

   Do the same for personal data: emails, usernames, names, ID-token claims and IP addresses. Find each place where they are logged, cached, put in the session or sent in an error report, and check that each is needed and expires as soon as it can.
3. **Tests and code quality.** Check:
   - one test module for each source module, and a docstring on each test;
   - missing cases: the flag off, 0, a negative value, `None`, empty, the wrong type;
   - **mutants:** break the code under at least 15 important tests, and report each test that still passes;
   - fixtures whose defaults make a test pass for the wrong reason, and state that leaks between tests, such as cache state;
   - tests that write to, flush or delete from a shared service, such as `cache.clear()` on a shared Redis;
   - the code itself: functions over 50 lines, nesting over 4, dead branches, magic numbers, names that lie, "is this needed?" code, signatures that do not match, wrong return types, and deprecation aliases.
4. **Docs.** Check every sentence of the README, the guides, the docstrings, the check messages and the PR description against:
   - the code at the current head: each setting, default, limit, check ID, reason code and example. Run each example.
   - the official docs of each external system: menu names, versions, claim names and defaults. Cite each URL.

   A claim about an external system needs a source: the URL or the source line that proves it. If the docs page does not load, read the project's source on GitHub. If that fails too, the row stays open, and the round is not clean.

   Also check that each anchor resolves, and check the STE wording. Give the lens the facts from any end-to-end run.
5. **State, cache, time and hooks** (every round). Check:
   - races and double use;
   - transactions and rollbacks: what a rollback brings back or loses, for each write and delete;
   - TTLs and deadlines;
   - clock skew and whole-second rounding;
   - each cache backend;
   - the public hook and mixin API;
   - every caller in the downstream repos.
6. **Users and operators** (every round). Check:
   - **downstream callers:** each public class, function, setting, default and hook that the diff changes. Find each subclass, override and caller in the downstream repos and deployments. Does each still work? Does the change need a version bump, a changelog entry or an upgrade note, and is the note right?
   - **failure handling:** for each new or changed failure, what the operator sees (log level, message, Sentry event, alert) and what the user sees (page, status, message). Can support find the cause from the logs alone? Is there noise that hides real errors?
   - **deploy and rollback:** old and new code side by side during a rolling deploy, work in flight across the upgrade (logins, sessions, cache entries, queued jobs), and a rollback after the new code has written state. Prove each with a run that mixes the base and the head.

**Area checks.** Add these rows to a lens only when the diff touches the area:
- lens 1: configuration: wrong or missing settings, system checks, safe defaults;
- lens 3: the version matrix: each supported language and framework version, each cache or database backend;
- lens 4: repo conventions: changelog, version, PR template, contributing rules;
- lens 5: performance and cost: extra cache, database or network calls per request, timeouts, retries;
- lens 6: i18n and accessibility of user-facing pages;
- security reviewer: new or changed dependencies: pins, licences, supply chain.

If CI cannot check something, run an **end-to-end agent** against real services, one at a time. It must restore every pin, environment and image when it ends.

## 4. Triage, fix, repeat

**Finding categories.** Every reviewer, including the synthesis reviewer,
puts each finding in one of three categories:

- **Blocking**: a defect that this change introduces or makes worse, or an
  acceptance criterion of the PR (its stated purpose, its docs, its tests)
  that is not met. Blocking findings go back to the fix session, and the
  review repeats, independently and over the whole PR, until none remain.
- **Follow-up**: a defect that already exists without this change and that
  the review found. It does not block the PR. It gets a home (the follow-up step of `/reviewloop`) and is
  kept in every report until the loop ends.
- **Optional**: an improvement that blocks nothing: style, naming, a small
  refactor, an extra test for code that already works.

The category is separate from the severity: a HIGH pre-existing defect is a
HIGH Follow-up, and a LOW defect that the PR adds is a LOW Blocking finding.



In the two-session loop, the review session (`/reviewloop`) does steps 1 to 4 and writes the triage as the hand-off file. The fix session (`/reviewfix`) does steps 5 and 6. The review session starts step 7 when the user runs `/reviewloop` again.

1. **Check coverage.** If a lens left rows undone, run it again on those rows. A round with undone rows is not clean.
2. **Run the synthesis reviewer.** Start one subagent with wave 1. It checks each finding as a reviewer writes it, and does a final pass over all reports at the end. It does not look for new problems. It:
   - verifies each candidate finding against the current code and the diff, with a run where it can;
   - removes duplicates, claims that the code does not support, and personal preferences that are not defects;
   - compares each verified finding with the existing GitHub feedback on the PR: review comments, review summaries and issue comments, resolved and open. It matches the actual defect, its impact and its remedy, not only the wording or the line number;
   - reads the comments that the user's account and earlier rounds already posted, too. A finding that one of them already raised or answered is not raised again; it records that comment's URL in `posted_in`;
   - keeps an uncertain match as a new finding, with `reported_in` empty;
   - marks a finding as already reported only when active feedback describes the same continuing issue, and puts the exact comment URL in `reported_in`;
   - checks that the work of this PR is not also done in another PR. List the other open PRs in the repo (`gh pr list --state open`) and, for a stack, the PRs above and below this one. Read their diffs. For each change in this PR, and for each fix that a finding proposes, look for the same change in another PR: the same function added or changed, the same bug fixed, the same setting, test or docs section. Match the intent, not only the file name. Report each overlap with the other PR's number and the exact file:line link, and say which PR should own the work. A fix that another PR already makes is not done again here: its verdict is "owned by #N";
   - decides for each verified finding whether it is **core** to this PR: this PR causes it or makes it worse, the PR's purpose, docs or tests depend on it, or it blocks the merge (a leak, a bypass, data loss, a broken upgrade, failing CI). Any other finding is not core, even when it is real and in a file that the PR touches. It can be addressed in another PR: name an open PR that covers it, or a new follow-up PR;
   - returns one list, most severe first: ID, severity, file:line, the defect, the scenario, the proof, the fix, `reported_in`, `posted_in`, `overlaps_with`, `core` (yes or no, with the reason and, for no, the target PR), and its verdict (keep, drop with the reason, merge with another ID, or owned by another PR). Then a separate list of the overlaps it found in the PR's own changes.
3. **Verify each finding yourself** before you accept it. Start from the synthesis list. Check each kept finding against the code. Drop wrong findings, and say why.
4. **Write the triage** in the scratchpad: each finding with its decision (fix, skip with a reason, or pre-existing: raise only).
5. **Write fix lists.** Give each fix agent a list that does not touch the same files as another agent. For each item:
   - the failing test comes first;
   - fix the siblings in the same commit: before the commit, search for each function that reads the same value (a path, a claim, a setting), apply the same rule to each one, and add a test that covers them together;
   - the agent proves the pinning test with a mutant;
   - the agent makes signed, title-only commits;
   - the agent does not push.
6. **Verify and push.** Check the commits, the signatures and the lint. Check `reviewDecision` (never push to an approved PR), then push.
7. **Repeat** with a new full round over the whole PR, including the fixes. Stop when a full round, with no undone rows, finds no Blocking finding, or after 5 rounds. If the same finding survives two fixes, stop and ask the user.

## 5. Report

For each PR, give:
- the rounds that ran, and the findings fixed by severity;
- the findings rejected, and why;
- the pre-existing items, to raise as separate PRs;
- the LOW findings that remain;
- the CI and lint status;
- the e2e results.

Ask for a human re-review only when CI is green and the last round was clean.
