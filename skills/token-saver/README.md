# token-saver

A Claude Code skill that cuts token use and makes long-running work survive usage limits.

- **`scripts/bgjob.sh`**: run any long command detached from the session. State, log and result live in files;
  `wait` blocks with zero tokens and prints one line; `--on-done` runs the follow-up even if the session is gone;
  `--retry`, `--timeout`, `--keep-awake`, `--notify`, `restart`, `stop`, `list`.
- **`scripts/limit_resume.sh`**: schedule a detached wake-up for the time a usage limit resets (notify, and
  optionally continue headlessly with the narrowest permissions you choose).
- **`SKILL.md`**: the rules (never poll, hand off through files), a handoff-file template, a paste-in brief for
  sub-agents, and a ranked list of other token-saving habits with sources.

## Install

```bash
cp -r skills/token-saver ~/.claude/skills/token-saver
chmod +x ~/.claude/skills/token-saver/scripts/*.sh
```

Requires bash and perl. Works on macOS and Linux. No network access, no credentials, nothing written outside
`$BGJOB_HOME` (default `~/.bgjobs`). See **Security & Permissions** in `SKILL.md`.

## Quick try

```bash
BG=~/.claude/skills/token-saver/scripts/bgjob.sh
$BG start demo -- bash -c 'sleep 3; echo hello'
$BG wait demo        # WATCH-DONE demo rc=0 ...
$BG result demo
```
