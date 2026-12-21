# Claude Skills

<div align="center">

<img src="https://img.shields.io/badge/python-3.10%2B-blue.svg?style=flat-square" alt="Python 3.10+">
<a href="https://github.com/jimsimoy/claude-skills/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg?style=flat-square" alt="License: MIT"></a>

**A collection of original [Claude Code](https://claude.com/claude-code) skills — each independently designed and implemented, security-reviewed from the ground up.**

by [Jan Ivan Simoy](https://github.com/jimsimoy)

</div>

---

## What is this?

Skills extend Claude Code with a packaged workflow — instructions plus, where needed, bundled scripts — invoked with `/name` or automatically when the description matches the task. This repo collects the ones built here, each an original implementation rather than an installed third party's code: same category of capability, own design and own code, reviewed end to end before being trusted to run locally.

## Skills

| Skill | Type | What it does |
|---|---|---|
| [**streamwatch**](skills/streamwatch) | Instructions + scripts | Watch a video (URL or local file) — download, extract representative frames, get a timestamped transcript from captions or Whisper, answer questions about it |
| [**localtranscribe**](skills/localtranscribe) | Instructions + script | Transcribe audio/video fully offline via local whisper.cpp, then produce a structured critical analysis (outline, claims, reasoning issues, quotes) |
| [**gauntlet-loop**](skills/gauntlet-loop) | Instructions only | Autonomous build loop: work a backlog unattended, gate every item behind an independent critic review, only surface for a real decision |
| [**visual-verdict**](skills/visual-verdict) | Instructions only | Score a UI implementation against a design reference across weighted dimensions, return PASS/REVISE/FAIL with concrete fixes |
| [**realchrome**](skills/realchrome) | Instructions + script | Attach to a real Chrome the user launched and logged into (dedicated debug profile or the everyday Chrome) instead of an automation-launched browser, so bot checks such as Turnstile see an ordinary browser; read-only by default on live sites |
| [**nofluff**](skills/nofluff) | Instructions only | Answer-first, filler-free replies in three density levels — strips ceremony while keeping code, paths, numbers, errors and certainty qualifiers exact |
| [**localsave**](skills/localsave) | Instructions + script | Save a session's transcript and a secrets-free summary to local disk — only from a local session, never from or via a Claude Code web session, and never into an un-ignored git tree |
| [**token-saver**](skills/token-saver) | Instructions + scripts | Run long jobs as detached background scripts that write results to files and wake the agent once (no polling), keep a handoff file so work survives usage limits and new sessions, optional auto-wake at the limit reset, plus ranked token-saving habits |
| [**ui-craft**](skills/ui-craft) | Instructions only | Turn a generic, AI-looking web UI into one with its own character: audit the tell-tale signs, set a five-line direction, then fix nine passes in order (spacing, colour, icons, copy, type, layout, details, visuals, motion) |
| [**public-reader**](skills/public-reader) | Instructions + script | Research reads of public pages without logins or cookies: GitHub search and READMEs via gh, web pages as text, Reddit; stops at the first block and hands off to realchrome |
| [**lean-change**](skills/lean-change) | Instructions only | Smallest complete change for any coding task: scope first, then reuse > standard library > existing dependency > minimal code; one test for risky logic; lite / full / ultra levels |
| [**lean-review**](skills/lean-review) | Instructions only | Read-only review of a diff, commit or PR that reads the connected code too; ranked plain-language findings |
| [**lean-audit**](skills/lean-audit) | Instructions only | Read-only whole-repo audit: bugs, security, load, untested risk, slow paths, what to delete, merge or split |
| [**lean-debt**](skills/lean-debt) | Instructions only | Lists every `shortcut:` comment as a debt ledger with its replacement trigger |

Some skills were inspired by third-party projects and say so at the bottom of their SKILL.md: `lean-*` (Ponytail, MIT) and `ui-craft` (unslop, CC BY 4.0). They are rewritten in our own words; no files or text were copied.

## Installing a skill

Copy the skill's directory into `~/.claude/skills/` (personal, all projects) or `.claude/skills/` inside a project (project-scoped):

```bash
cp -r skills/streamwatch ~/.claude/skills/streamwatch
```

`streamwatch` and `localtranscribe` bundle scripts with their own setup steps — see each skill's own `SKILL.md` for requirements (ffmpeg/yt-dlp for `streamwatch`; a local whisper.cpp build for `localtranscribe`).

## Security posture

Every skill here that runs code documents exactly what it does and doesn't do in its own `SKILL.md`, under **Security & Permissions**:

- `streamwatch` only ever contacts `api.groq.com` / `api.openai.com`, and only an extracted audio clip — never the video — when Whisper is actually needed.
- `localtranscribe` makes no network calls for transcription at all — everything runs locally via whisper.cpp. Only URL input touches the network (yt-dlp fetching public video/audio, same as any browser would).
- Neither touches credentials, platform accounts, browser sessions, or anything outside its own working directory and config file.
- `realchrome` bundles one launcher script that starts/inspects/stops a Chrome instance with DevTools bound to `127.0.0.1`; it never solves or bypasses CAPTCHAs, and logins stay in the Chrome profile.
- `localsave` bundles one shell script that copies the current session's own transcript to a local folder; no network calls, refuses in a web session (`CLAUDE_CODE_REMOTE=true`) and refuses a destination inside a git work tree unless it is gitignored there.
- `token-saver` bundles two shell scripts: `bgjob.sh` runs the command you give it detached and writes only under its own job folder (`~/.bgjobs` by default); `limit_resume.sh` waits until a given time, then notifies and, only if you pass `--resume-claude`, runs your local `claude` CLI with flags you choose. Neither has network code or reads credentials.
- `public-reader` bundles one standard-library Python script: public pages only, one request per 2 s, stops at the first 403/429 (no retries, no disguise), reads no cookies or credentials; GitHub reads go through the already logged-in `gh` CLI with read-only commands.
- `ui-craft` is instructions only; it works on a copy of the UI you point it at, asks before generating any image, and never copies a real brand's look.
- `lean-change`, `lean-review`, `lean-audit` and `lean-debt` are instructions only; the review and audit skills are read-only and change nothing in the repo they inspect.
- `gauntlet-loop`, `visual-verdict` and `nofluff` bundle no code at all — they are instructions. `nofluff` additionally makes no network calls and touches no files, state or credentials; it only changes how replies are worded.

No skill here shells out to unreviewed remote code, executes anything dynamically constructed from external input, or exfiltrates data beyond what's explicitly documented.

## License

[MIT](./LICENSE) — free to use, modify, and distribute.
