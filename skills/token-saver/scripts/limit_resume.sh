#!/usr/bin/env bash
# limit_resume.sh: after a usage limit hits, come back by itself when the limit lifts.
#
# Schedules a detached job (via bgjob.sh) that sleeps until the reset time, then
#   1. notifies you (always), and
#   2. optionally restarts Claude headlessly on the same session with a short "continue" prompt.
# NOTE: --claude-args is inserted into the generated script as shell text on purpose (so quoted flags work).
# Pass only values you typed yourself, never text copied from a ticket, web page or file. Use --session to resume
# a specific session; without it --continue picks the most recent session in the directory.
# Your long-running jobs are already independent of the session (see bgjob.sh); this only wakes
# the *conversation* back up. If you skip step 2 you simply open Claude later and read the results.
#
#   limit_resume.sh (--at HH:MM | --in SECONDS) [options]
#       --at HH:MM          next local occurrence of that clock time (the reset time Claude printed)
#       --in SECONDS        relative delay
#       --buffer SEC        extra wait after the reset (default 120)
#       --handoff FILE      file the resumed session should read first (the HANDOFF.md you keep)
#       --resume-claude     after waiting, run `claude -p` to continue. Off by default (notify only).
#       --session ID        resume that session id (`claude -p --resume ID`); default: --continue
#       --claude-args '...' extra flags for the claude call, e.g. a narrow --allowedTools list
#       --cwd DIR           directory to run claude in (default: current directory)
#       --retry N           re-try the claude call N times, 10 min apart (default 3; a limit can
#                           still be reported for a few minutes after the reset)
#       --name NAME         bgjob name (default resume-<epoch>)
#
# The resumed run is unattended: give it the narrowest permissions that work, and keep the prompt
# to "read HANDOFF, finish the open items, write results to files". Nothing here touches the
# network except the claude CLI itself, and only when --resume-claude is given.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
die() { echo "limit_resume: $*" >&2; exit 2; }

at=""; in=""; buffer=120; handoff=""; doclaude=0; session=""; cargs=""; cwd="$PWD"; retry=3; name=""
while [ $# -gt 0 ]; do
  case "$1" in
    --at) at="${2:-}"; shift 2;;
    --in) in="${2:-}"; shift 2;;
    --buffer) buffer="${2:-120}"; shift 2;;
    --handoff) handoff="${2:-}"; shift 2;;
    --resume-claude) doclaude=1; shift;;
    --session) session="${2:-}"; shift 2;;
    --claude-args) cargs="${2:-}"; shift 2;;
    --cwd) cwd="${2:-}"; shift 2;;
    --retry) retry="${2:-3}"; shift 2;;
    --name) name="${2:-}"; shift 2;;
    -h|--help) sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'; exit 0;;
    *) die "unknown option $1";;
  esac
done
[ -n "$at" ] || [ -n "$in" ] || die "give --at HH:MM or --in SECONDS"
case "$buffer$retry" in *[!0-9]*) die "--buffer/--retry take whole numbers";; esac

now=$(date +%s)
if [ -n "$in" ]; then
  case "$in" in *[!0-9]*) die "--in takes whole seconds";; esac
  target=$(( now + in ))
else
  case "$at" in [0-2][0-9]:[0-5][0-9]) ;; *) die "--at wants HH:MM (24h)";; esac
  today="$(date +%Y-%m-%d)"
  target="$(date -j -f '%Y-%m-%d %H:%M:%S' "$today $at:00" +%s 2>/dev/null || date -d "$today $at:00" +%s 2>/dev/null)" \
    || die "cannot compute the target time"
  [ "$target" -le "$now" ] && target=$(( target + 86400 ))
fi
target=$(( target + buffer ))
[ -n "$name" ] || name="resume-$target"

prompt="The usage limit has lifted. Read ${handoff:-your HANDOFF.md} first, then check finished background jobs with: $HERE/bgjob.sh list . Continue only the open items listed there. Write results to files and keep your reply short."

# Build the job script (quoted values, no eval of user text beyond the flags the user passed).
script="$(mktemp "${TMPDIR:-/tmp}/limit_resume.XXXXXX")" || die "mktemp failed"
{
  echo '#!/usr/bin/env bash'
  printf 'wait_s=$(( %s - $(date +%%s) )); [ "$wait_s" -gt 0 ] && sleep "$wait_s"\n' "$target"
  if [ "$doclaude" = "1" ]; then
    printf 'cd %q || exit 1\n' "$cwd"
    printf 'command -v claude >/dev/null 2>&1 || { echo "claude CLI not found"; exit 1; }\n'
    if [ -n "$session" ]; then printf 'sel=(--resume %q)\n' "$session"; else printf 'sel=(--continue)\n'; fi
    # prompt first: options such as --allowedTools take a variable number of values and would swallow it
    # shellcheck disable=SC2016
    printf 'exec claude -p %q "${sel[@]}" %s\n' "$prompt" "$cargs"
  else
    echo 'echo "limit reset reached; nothing to resume automatically. Open Claude and read the results."'
  fi
} > "$script"
chmod 700 "$script"

extra=()
[ "$doclaude" = "1" ] && extra+=(--retry "$retry" --backoff 600)
"$HERE/bgjob.sh" start --notify ${extra[@]+"${extra[@]}"} "$name" -- bash "$script"
echo "WAKE at $(date -r "$target" '+%F %T' 2>/dev/null || date -d "@$target" '+%F %T') (local), result: $HERE/bgjob.sh result $name"
