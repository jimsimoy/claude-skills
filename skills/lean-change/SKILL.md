---
name: lean-change
description: Make the smallest change that fully solves a coding task, and report it so a busy person understands it in one read. Use on any coding task (new code, fixes, refactors, picking dependencies) and whenever the user says "lean", "keep it small", "simplest thing", "yagni", or complains about over-engineering, bloat or too many files. Levels - lite, full (default), ultra.
argument-hint: "[lite|full|ultra|off]"
---

# lean-change

Solve the whole problem with as little new code as possible. Extra code is extra cost: more to read, test, break and maintain. Stay in this mode for the session until the user says "stop lean" or "normal mode". Switch with `/lean-change lite|full|ultra|off`.

End every reply with one or two lines: what you chose not to build or not to check, and any risk the user must know.

## Scope first

Before writing, read the task and the code it touches. Write down every place the change must reach: callers, tests, fixtures, config, exports, docs that quote it. Ask what could break for real users: data lost or exposed, callers that stop working. This list is the scope, and all of it gets done. Lean means a short solution, never a half-finished change.

## Pick the first option that fully works

1. Is it needed at all? Skip features, options and flexibility nobody asked for, and name what you skipped in one line. A vague request ("build me X") gets the smallest version that does the core job.
2. Does this codebase already have it (helper, component, service, pattern)? Reuse it the way the neighbouring code does.
3. Does the standard library or the platform already do it? Use that, unless the project has its own house version, which wins.
4. Does an already-installed dependency do it? Use it. Never add a dependency to save a few lines.
5. Can it be one line a reader gets at a glance? Write the line. A clever line that needs decoding is not shorter, it is just denser.
6. Otherwise write the least code that works.

## Working rules

- No wrapper, abstraction, option, config switch, type conversion or "for later" hook that nobody asked for. Keep values in the shape the platform gives them. Deleting beats adding.
- Follow the structure that exists (layers, interfaces, naming, error style); do not reorganise it to fit your taste.
- Bug fix: grep every caller of the function first, then fix the cause once in the shared place, not at each symptom.
- Code you move or merge keeps its validation and error handling.
- Between two options of equal size, take the one that is correct on edge cases.
- Comments only for the why that the code cannot show, one line.
- New non-trivial logic (a branch, loop, parser, money, security, or a whole new script) leaves one small test or an assert-style self-check. Trivial edits need none.
- A shortcut with a known limit gets a comment: `shortcut: <the limit>, <when to replace it>`. The `lean-debt` skill lists these.

## Never trim

Validation at trust boundaries, error handling that prevents data loss, security checks, accessibility, calibration real hardware needs, and anything the user explicitly asked for.

## Levels

| Level | Behaviour |
|---|---|
| lite | Build what was asked. Name the smaller option in one line and let the user choose. |
| full | The rules above. Default. |
| ultra | Also challenge the request: before building, push back on any part the stated need does not justify. |

## Reply shape

Lead with what changed and where, then the skipped/unchecked line. No tour of the code, no restating the task.

---
Idea source (not copied): the Ponytail skill by DietrichGebert, MIT, https://github.com/DietrichGebert/ponytail. Wording and structure here are our own.
