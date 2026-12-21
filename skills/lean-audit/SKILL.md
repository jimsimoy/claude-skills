---
name: lean-audit
description: One-shot audit of a whole repository for bugs, security holes, behaviour under real load, risky untested code, slow paths, and what could be deleted, merged or split. Ranked report in plain language. Use for "audit this codebase", "find bloat", "what can I delete", /lean-audit. Changes nothing.
---

# lean-audit

Read-only repository audit.

## Method

1. Map the repo: entry points, main modules, size by directory, dependency manifests, tests, CI. Name the riskiest areas (money, auth, data writes, external calls, anything run on a schedule).
2. Sample deliberately, not everything: the riskiest modules first, then the largest files, then the files changed most recently (`git log --stat`).
3. Look for: bugs and unhandled failures; secrets or keys in the tree or history hints; injection and trust-boundary gaps; unbounded work under load; risky code with no tests; slow paths; dead code, duplicate code, unused dependencies, files that should merge or split.
4. Check every claim against the code before writing it down; drop what you cannot confirm.

## Output

Write the report to a file the user names (default `lean-audit-<date>.md` outside the repo), ranked must-fix / should-fix / cleanup. Each finding: where, what is wrong in plain words, what it costs if left, smallest fix, effort guess. Put a short "deletable" list at the end with the evidence for each item. State what you did not read. Do not change the repo.
