---
name: lens-review
description: Use when reviewing a PR (or a reviewloop round) before asking human reviewers for a review or re-review, so they find nothing new. Runs one agent per lens over the WHOLE diff (inputs, secrets, tests/quality, docs, state), each with a coverage table and proven findings.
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

Use one agent for each lens. Run all five lenses in every round. Run at most 4–5 agents at once; if only four fit, give lens 5 and lens 2 to one agent. Each lens covers the WHOLE diff, file by file and function by function.

1. **Inputs, conversions and comparisons.** For each setting, parameter, claim, cache value and hook argument, ask:
   - Can a value pass one stage, such as a system check, a builder or a validator, and then fail later?
   - Can it give a 500 where the docs promise a refusal?
   - Is any comparison too loose or too strict? Look at case, whitespace, type, bool against int, float against int, None against "", Unicode, iterators and Mapping subclasses.
   - Does each place that builds a URL handle an existing query, a fragment, a trailing `?` or `&`, and a duplicate parameter?

   Fuzz the shared rule code against each place that uses it.
2. **Secrets.** List each secret, for example codes, state, verifiers, nonces, client secrets, tokens, grants, session ids and auth headers. For each one, find every path to:
   - error reports: locals, `request.META`, headers, settings, exception text, and the `__cause__` and `__context__` chains;
   - logs, exception messages, URLs, response bodies and headers, cache keys, and Sentry.

   Test every URL shape against every redaction helper and each of its callers: query only, fragment only, query and fragment, percent-encoded, and a credential in the path.

   Prove each path with the framework's real reporter. Also check for over-hiding that removes useful debug data.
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

If CI cannot check something, run an **end-to-end agent** against real services, one at a time. It must restore every pin, environment and image when it ends.

## 4. Triage, fix, repeat

1. **Check coverage.** If a lens left rows undone, run it again on those rows. A round with undone rows is not clean.
2. **Verify each finding yourself** before you accept it. Drop wrong findings, and say why. Merge duplicates.
3. **Write the triage** in the scratchpad: each finding with its decision (fix, skip with a reason, or pre-existing: raise only).
4. **Write fix lists.** Give each fix agent a list that does not touch the same files as another agent. For each item:
   - the failing test comes first;
   - fix the siblings in the same commit: before the commit, search for each function that reads the same value (a path, a claim, a setting), apply the same rule to each one, and add a test that covers them together;
   - the agent proves the pinning test with a mutant;
   - the agent makes signed, title-only commits;
   - the agent does not push.
5. **Verify and push.** Check the commits, the signatures and the lint. Check `reviewDecision` (never push to an approved PR), then push.
6. **Repeat** with a new full round over the whole PR, including the fixes. Stop when a full round, with no undone rows, finds no in-scope MEDIUM or higher, or after 5 rounds. If the same finding survives two fixes, stop and ask the user.

## 5. Report

For each PR, give:
- the rounds that ran, and the findings fixed by severity;
- the findings rejected, and why;
- the pre-existing items, to raise as separate PRs;
- the LOW findings that remain;
- the CI and lint status;
- the e2e results.

Ask for a human re-review only when CI is green and the last round was clean.
