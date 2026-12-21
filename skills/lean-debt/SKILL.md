---
name: lean-debt
description: List every `shortcut:` comment in the repo as a debt ledger (what was left out, the limit, when to replace it). One-shot report, changes nothing. Use for "list the shortcuts", "what did lean defer", "lean debt", /lean-debt.
---

# lean-debt

Read-only. The `lean-change` skill marks deliberate shortcuts with a comment of the form `shortcut: <the limit>, <when to replace it>`.

1. Search comments only, skipping dependency, build and skill folders: `grep -rnE '(//|#|--|/\*|<!--)[[:space:]]*shortcut:' . --exclude-dir={node_modules,.git,dist,build,.claude,skills}`.
2. For each hit give: file:line, the limit, the replacement trigger, and whether the trigger looks reached now (check the code around it and, if a number is named, the real figure).
3. Group by urgency: trigger already met, near, far. End with the count and the one item to fix first.

Do not edit anything.

---
Idea source (not copied): the debt-ledger skill of the Ponytail project (MIT, https://github.com/DietrichGebert/ponytail). Wording here is our own.
