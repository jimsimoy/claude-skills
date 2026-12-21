---
name: token-saver
description: Save tokens and make long work survive usage limits. Run any job longer than a minute or two as a detached background script that writes its result to a file and wakes the agent once, instead of polling it; keep state in a handoff file so a new session, a /clear or a limit reset loses nothing; and apply the context, output and delegation habits that cut token use. Use when starting a build, render, download, test run, deploy, crawl, batch or any other long process, when briefing sub-agents, when the user says "save tokens", "don't poll", "run it in the background", "survive the token limit", "resume after the limit", or when a usage limit is near or has just hit.
---

# token-saver: background scripts instead of polling, state on disk instead of in context

Two costs this skill removes:

1. **Waiting costs tokens when the agent does it.** Every poll, `sleep` loop and "is it done yet?" turn
   re-sends the whole conversation. A script waiting costs nothing.
2. **A usage limit or a dead session loses everything that lived only in the conversation.** A job that
   is a child of the session, and a plan that exists only in context, both die with it.

The fix is the same for both: **the job runs detached, its state and result live in files, and the agent
reads one line when it is done.**

## Rules (follow these every time)

1. **Anything that can take more than ~1 minute runs detached**, never in the foreground, never polled.
2. **Start it with `bgjob.sh`** (below). It survives the session ending, a limit, a closed terminal.
3. **Put the deterministic follow-up inside the job** (`--on-done`): verify, copy, render the next stage,
   write the result file. Only *judgement* needs an agent, so only judgement wakes one.
4. **Never poll.** No `sleep` loops, no repeated `status` calls, no `tail -f`. One `wait` in the background,
   or just come back later and read `result`.
5. **Keep a handoff file** (template below) updated at each milestone, so any fresh session can resume
   from files alone.
6. **Make steps idempotent** (skip work whose output already exists) so `bgjob.sh restart` is always safe.
7. **Reports are short and point to files.** Findings go in a file; the reply says where, in a few lines.

## 1. Run a job detached: `scripts/bgjob.sh`

Install path is wherever the skill is installed, e.g. `~/.claude/skills/token-saver/scripts/bgjob.sh`.

```bash
BG=~/.claude/skills/token-saver/scripts/bgjob.sh

# start: returns at once; the job is detached (own session), logs to a file, keeps state on disk
$BG start --on-done 'python3 verify.py "$BGJOB_DIR/log" > "$BGJOB_DIR/verify.txt"' \
          --retry 2 --backoff 120 --timeout 7200 --keep-awake --notify \
          render-batch -- ./render_all.sh --out build/

# wake exactly once when it ends (run this with the harness's background option; costs no tokens waiting)
$BG wait render-batch            # prints: WATCH-DONE render-batch rc=0 elapsed=412s log=...  (exit 0 only if DONE)

# or do nothing now, and read the outcome whenever you come back (next turn, next session, after a limit)
$BG result render-batch 15       # status line + last 15 log lines
$BG list                         # every job, one line each
$BG restart render-batch         # run the same command again (steps must be idempotent)
$BG stop render-batch
```

States: `RUNNING`, `DONE`, `FAIL`, `TIMEOUT`, `STOPPED`, `LOST` (the runner vanished, e.g. a reboot; `restart` it).
Files per job in `${BGJOB_HOME:-~/.bgjobs}/<name>/`: `log`, `state`, `rc`, `summary`, `on_done.log`, and a `.done`
or `.fail` marker. The marker makes `[ -e .../.done ]` a free check for any other script.

### Which waiting mechanism to use

| Situation | Use |
|---|---|
| You have other work to do meanwhile and want one wake-up | `bgjob.sh wait NAME` with the harness's background-run option, or a Monitor for several events |
| Nothing else to do, or the limit is near | Start the job, write the handoff, stop. Read `result` later |
| A sub-agent started the job | The sub-agent ends its turn with a hand-back naming the job. The parent runs `wait` in the background and re-engages the sub-agent only for judgement |
| Many jobs, wake on each | One `wait` per job, or a Monitor loop that prints one line per finished job |

A background command started by the harness is tied to the session: if the session dies, it may die too.
`bgjob.sh` jobs are detached on purpose; use it for anything you want to outlive the conversation.

## 2. Surviving a usage limit

What a limit does: the conversation stops answering until the window resets. Nothing in your **files**
is affected, and a **detached job keeps running**. So the strategy is to make sure that when the limit hits,
everything important is already in a file or already running.

**Before the limit (always, cheap):**
- Start long work with `bgjob.sh` and `--on-done` doing the full deterministic tail of the task.
- Update `HANDOFF.md` at every milestone (template below). One screen: done, running, next, files.
- Save intermediate results to files as you go; never hold the only copy of a result in context.
- Commit by explicit path when the work is in a repo, so nothing depends on a working tree state.

**When the limit hits:** do nothing clever. The jobs finish, the files are written. When the limit lifts,
open a session and say "read HANDOFF.md and `bgjob.sh list`". That is the whole recovery.

**Optional auto-wake: `scripts/limit_resume.sh`** schedules a detached waiter for the reset time:

```bash
LR=~/.claude/skills/token-saver/scripts/limit_resume.sh
$LR --at 15:10                                   # notify at the reset time (+2 min buffer)
$LR --at 15:10 --handoff HANDOFF.md --resume-claude --session <session-id> \
    --claude-args '--allowedTools "Read,Write,Bash(git status)"'   # also continue headlessly
```

Caveats, stated plainly:
- Auto-resume runs Claude **unattended**. Give it the narrowest tool permissions that work, a prompt that says
  "read the handoff, finish the open items, write results to files", and read what it did afterwards.
- Reports exist of headless `claude -p` still claiming a limit for a few minutes after the reset, and of
  `--resume` after a limit not restoring context. `limit_resume.sh` therefore retries (3 times, 10 min apart)
  and always notifies; if the resumed run fails, the handoff file plus a fresh session still recover fully.
- Whether harness-started background tasks survive a limit is not documented. Don't rely on it; use `bgjob.sh`.
- A sleeping laptop does not run jobs. `--keep-awake` (macOS `caffeinate`) holds it awake while a job runs.
- A reboot ends a job (`LOST`); `restart` it, which is why steps must be idempotent.

## 3. Handoff file template (copy to the project as `HANDOFF.md`)

```markdown
# HANDOFF  (updated YYYY-MM-DD HH:MM)
Goal: <one line>
## Done (verified)            - <thing> -> <file or commit>
## Running                    - <bgjob name>: what it does, expected result file, how to read: bgjob.sh result <name>
## Next (in order)            1. <step>   2. <step>
## Needs a human decision     - <one specific question> (default if no answer: <x>)
## Files that matter          - <path>: <why>
## Do not                     - <hard rules, e.g. never publish without approval>
```

## 4. Brief for sub-agents (paste into every sub-agent prompt)

> **Token-saving protocol.** Never poll or sleep-loop. Any job over 2 minutes runs detached with `bgjob.sh start`,
> with the deterministic follow-up in `--on-done`. End your turn with a short hand-back naming the job, its log,
> its result file and the next step. Save results to files as you go; report in under 15 lines and point to files.

## 5. Other token-saving habits (ranked by usual payoff)

**Context hygiene**
- `/clear` between unrelated tasks; a long, mixed context is re-sent on every turn.
- `/compact` at a natural break rather than waiting for auto-compaction, and say what to keep
  (`/compact keep the failing test names and the file list`). Some users lower the auto-compact threshold with
  `CLAUDE_AUTOCOMPACT_PCT_OVERRIDE`; check the current docs for the exact name and range before relying on it.
- Use `/context` to see what is consuming space and `/usage` to see spend, before guessing.
- Put durable facts in files (`CLAUDE.md`, handoff, notes), not in chat; keep `CLAUDE.md` short, it is loaded every session.

**Output hygiene** (the biggest silent cost is tool output you didn't need)
- Filter at the source: `grep -c`, `head -n`, `tail -n`, `jq '.field'`, `wc -l`, `--quiet` flags, test runners with
  failures-only output. Redirect noisy commands to a file and read only the tail.
- Read files with offset and limit, or search first, instead of opening large files whole. Name exact files in prompts;
  vague prompts trigger broad scans.
- Don't re-read a file you just wrote or edited; the tool already reported success or failure.
- Ask for diffs and summaries, not full dumps; ask sub-agents for the conclusion, not the transcript.

**Delegation**
- Use sub-agents for noisy exploration (many files, logs, web pages) so the clutter stays out of the main context,
  but scope them tightly: each one pays its own start-up cost and can wander. Don't spawn one for a two-step lookup.
- Send independent tool calls in one batch (parallel) instead of one per turn.
- Use a smaller, cheaper model for mechanical sub-tasks (formatting, extraction, simple edits); keep the strongest
  model for design and judgement. Lower the reasoning effort for simple edits.

**Fixed overhead**
- Disable MCP servers you aren't using: every enabled server adds tool definitions to the context on every turn.
  Prefer on-demand (deferred) tool loading where the harness offers it.
- Keep the stable part of the prompt stable: prompt caching reads repeated prefixes at a fraction of the input price,
  so changing the system prompt, tool list or early messages mid-session throws that discount away.
- Skills load their body only when triggered, so keep descriptions precise and push detail into referenced files.

**Process**
- Plan before a big change (a cheap read-only pass), then execute; rework is the most expensive token sink.
- Verify with a script (tests, linters, a checker) that prints one line, not by re-reading everything.
- Don't ask the model to do what a script does exactly: counting, sorting, diffing, format conversion, polling.

These come from Anthropic's own guidance on getting more from sessions plus widely shared community practice; the
percentage savings quoted in blog posts are not independently verified, so measure with `/usage` on your own work.

Sources: [Anthropic: Maximizing the value of your Claude Code sessions](https://claude.com/resources/articles/maximizing-the-value-of-your-claude-code-sessions);
[KDnuggets: 7 practical ways to reduce Claude Code token usage](https://kdnuggets.com/7-practical-ways-to-reduce-claude-code-token-usage);
[Composio: 9 ways to cut token consumption in Claude Code](https://composio.dev/blog/ways-to-cut-token-consumption-in-claude-code);
[Analytics Vidhya: 23 tips for Claude Code token saving](https://www.analyticsvidhya.com/blog/2026/05/tips-for-claude-code-token-saving/);
GitHub issues on auto-resume after limit resets and headless-mode limit reporting (search the `anthropics/claude-code` tracker).

## Security & Permissions

- `bgjob.sh` runs **exactly the command you give it**, as you, detached, and writes only under `$BGJOB_HOME`
  (default `~/.bgjobs`). It has no network code and reads no credentials. Job names are restricted to
  `[A-Za-z0-9._-]` and the command is stored with shell quoting, not re-parsed from text.
- `--on-done` runs the shell snippet you pass; treat it like any command you would type. Never build it from
  untrusted text (web pages, file contents, tool output).
- Logs can contain whatever the job prints. Don't print secrets in jobs, and keep `$BGJOB_HOME` out of git.
- `limit_resume.sh` only waits and notifies, unless you pass `--resume-claude`, in which case it runs the local
  `claude` CLI unattended with the flags you give it. It never talks to the network itself and never touches any
  web/cloud session feature. Restrict its permissions with `--claude-args`.
- Notifications use the OS notifier (`osascript` / `notify-send`) or `BGJOB_NOTIFY_CMD` if you set one; nothing is
  sent anywhere by default.
- Requires bash, perl (for `setsid`, which macOS lacks) and standard Unix tools. Works on macOS and Linux.
