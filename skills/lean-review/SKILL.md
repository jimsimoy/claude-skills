---
name: lean-review
description: Review a change (diff, commit, branch or PR) for correctness, safety, real-load behaviour, missing tests, speed and unneeded code. Reads the code the change connects to, not only the diff. Findings in plain language, ranked. Use for "review this", "code review", "review the last commit", "is this over-engineered", /lean-review. Changes nothing.
---

# lean-review

Read-only. Find what is wrong or wasteful in a change, and say it so a non-specialist can act on it.

## Method

1. Get the change (`git diff`, `git show`, or the PR diff via `gh`). Name its intent in one sentence; if you cannot, that is finding one.
2. Read beyond the diff: callers of every changed function, the tests that cover it, config and fixtures it touches. A diff alone hides most breakage.
3. Check each of these and note only real problems:
   - Logic: wrong branch, off-by-one, unhandled empty/null/error, wrong assumption about input.
   - Safety: injection, secrets, unchecked trust boundary, permission gaps, data that could be lost or exposed.
   - Load: unbounded loops or queries, work repeated per item, memory growth, missing timeouts.
   - Tests: risky logic with no test; tests that cannot fail.
   - Speed: an obviously slow path on a hot route.
   - Surplus: code, options or files the change did not need; something the standard library or the codebase already does.
4. Rank: must-fix (breaks or harms), should-fix, nit. Skip taste-only comments.

## Output

For each finding: severity, file:line, what is wrong in one plain sentence, what happens to a user if it ships, the smallest fix. End with a one-line verdict (ship / fix first) and what you could not check. Do not edit files and do not post comments unless the user asks.

---
Idea source (not copied): the review skill of the Ponytail project (MIT, https://github.com/DietrichGebert/ponytail). Wording here is our own.
