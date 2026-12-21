#!/usr/bin/env bash
# bgjob.sh: run long commands detached from the agent session, with state on disk.
#
# The job is NOT a child of the Claude Code session: it survives the session ending, a usage
# limit, a closed terminal and a /clear. Waiting for it costs zero tokens. The result is a file.
#
#   bgjob.sh start [opts] NAME -- CMD [ARGS...]   start detached, return at once
#       --on-done 'SHELL CMD'   run when the job ends (any outcome); sees $BGJOB_NAME $BGJOB_STATE
#                               $BGJOB_RC $BGJOB_DIR. Runs even if the agent session is gone.
#       --retry N               re-run up to N more times on failure (default 0)
#       --backoff SEC           wait SEC*attempt between retries (default 60)
#       --timeout SEC           kill the job after SEC seconds (state TIMEOUT)
#       --keep-awake            macOS: hold the machine awake while the job runs (caffeinate)
#       --notify                desktop notification when the job ends
#   bgjob.sh wait NAME [--poll SEC]   block until the job ends, print ONE line, exit 0 only if DONE.
#                                     Run it with the harness's run_in_background to get one wake-up.
#   bgjob.sh status NAME              one line: STATE NAME rc=.. elapsed=.. log=..
#   bgjob.sh result NAME [LINES]      the status line plus the last LINES (default 15) of the log
#   bgjob.sh list                     one line per job
#   bgjob.sh restart NAME             run the same command again (make your steps idempotent)
#   bgjob.sh stop NAME                terminate a running job (state STOPPED)
#
# States: RUNNING DONE FAIL TIMEOUT STOPPED LOST (runner vanished, e.g. reboot; use restart).
# Files:  $BGJOB_HOME/NAME/{cmd.sh,log,state,rc,summary,on_done.log,.done|.fail}
# Env:    BGJOB_HOME (default ~/.bgjobs), BGJOB_NOTIFY_CMD (optional; called with the message as $1).
# No network access, no credentials, nothing outside $BGJOB_HOME is written by this script.
set -u

HOME_DIR="${BGJOB_HOME:-$HOME/.bgjobs}"
SELF="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"

die() { echo "bgjob: $*" >&2; exit 2; }

valid_name() { case "$1" in ''|*[!A-Za-z0-9._-]*|.*) return 1;; esac; return 0; }

jobdir() { valid_name "${1:-}" || die "bad job name '${1:-}' (use letters, digits, . _ -)"; echo "$HOME_DIR/$1"; }

now() { date +%s; }

state_of() { cat "$1/state" 2>/dev/null || echo "UNKNOWN"; }

# A RUNNING job whose runner process is gone is LOST (reboot, kill -9).
reconcile() {
  local d="$1" st pid
  st="$(state_of "$d")"
  if [ "$st" = "RUNNING" ]; then
    pid="$(cat "$d/pid" 2>/dev/null || true)"
    if [ -z "$pid" ] || ! kill -0 "$pid" 2>/dev/null; then
      printf 'LOST' > "$d/state"; st="LOST"
    fi
  fi
  echo "$st"
}

status_line() {
  local d="$1" name st rc started ended el
  name="$(basename "$d")"; st="$(reconcile "$d")"
  rc="$(cat "$d/rc" 2>/dev/null || echo "-")"
  started="$(cat "$d/started" 2>/dev/null || echo 0)"
  ended="$(cat "$d/ended" 2>/dev/null || echo "$(now)")"
  el=$(( ended - started ))
  echo "$st $name rc=$rc elapsed=${el}s log=$d/log"
}

notify() {
  local msg="$1"
  if [ -n "${BGJOB_NOTIFY_CMD:-}" ]; then "$BGJOB_NOTIFY_CMD" "$msg" >/dev/null 2>&1 || true; return; fi
  if command -v osascript >/dev/null 2>&1; then
    osascript -e "display notification \"${msg//\"/}\" with title \"bgjob\"" >/dev/null 2>&1 || true
  elif command -v notify-send >/dev/null 2>&1; then
    notify-send "bgjob" "$msg" >/dev/null 2>&1 || true
  fi
}

# ---------------------------------------------------------------- the detached runner
cmd_run() {
  local d="$1"
  local retry backoff timeout keepawake notifyflag
  retry="$(cat "$d/opt_retry")"; backoff="$(cat "$d/opt_backoff")"; timeout="$(cat "$d/opt_timeout")"
  keepawake="$(cat "$d/opt_keepawake")"; notifyflag="$(cat "$d/opt_notify")"
  echo $$ > "$d/pid"; printf 'RUNNING' > "$d/state"; now > "$d/started"
  rm -f "$d/ended" "$d/rc" "$d/.done" "$d/.fail" "$d/timedout" "$d/stopped"

  if [ "$keepawake" = "1" ] && command -v caffeinate >/dev/null 2>&1; then caffeinate -i -w $$ & fi

  local attempt=0 rc=0 cpid wpid
  while :; do
    attempt=$(( attempt + 1 ))
    echo "[bgjob $(date '+%F %T')] attempt $attempt: start" >> "$d/log"
    # perl exec's bash, so $! is the pid of the new session leader (= its process-group id)
    perl -MPOSIX -e 'POSIX::setsid(); exec @ARGV' -- bash "$d/cmd.sh" >> "$d/log" 2>&1 < /dev/null &
    cpid=$!; echo "$cpid" > "$d/cpid"
    wpid=""
    if [ "$timeout" -gt 0 ] 2>/dev/null; then
      ( sleep "$timeout"; touch "$d/timedout"; kill -TERM -- "-$cpid" 2>/dev/null; sleep 5; kill -KILL -- "-$cpid" 2>/dev/null ) &
      wpid=$!
    fi
    wait "$cpid"; rc=$?
    [ -n "$wpid" ] && kill "$wpid" 2>/dev/null
    echo "[bgjob $(date '+%F %T')] attempt $attempt: exit $rc" >> "$d/log"
    [ "$rc" -eq 0 ] && break
    [ -e "$d/timedout" ] && break
    [ -e "$d/stopped" ] && break
    [ "$attempt" -gt "$retry" ] && break
    # wait out the backoff in one-second steps so `stop` takes effect during it
    local w=$(( backoff * attempt ))
    while [ "$w" -gt 0 ] && [ ! -e "$d/stopped" ]; do sleep 1; w=$(( w - 1 )); done
    [ -e "$d/stopped" ] && break
  done

  local st
  if [ -e "$d/stopped" ]; then st="STOPPED"
  elif [ -e "$d/timedout" ]; then st="TIMEOUT"
  elif [ "$rc" -eq 0 ]; then st="DONE"
  else st="FAIL"; fi
  echo "$rc" > "$d/rc"; now > "$d/ended"
  if [ "$st" = "DONE" ]; then : > "$d/.done"; else : > "$d/.fail"; fi
  printf '%s' "$st" > "$d/state"
  { status_line "$d"; echo "last: $(tail -n 2 "$d/log" | tr '\n' ' ' | cut -c1-300)"; } > "$d/summary"

  local ondone; ondone="$(cat "$d/on_done" 2>/dev/null || true)"
  if [ -n "$ondone" ]; then
    BGJOB_NAME="$(basename "$d")" BGJOB_STATE="$st" BGJOB_RC="$rc" BGJOB_DIR="$d" \
      bash -c "$ondone" > "$d/on_done.log" 2>&1 < /dev/null
    echo "on_done rc=$?" >> "$d/summary"
  fi
  [ "$notifyflag" = "1" ] && notify "$st $(basename "$d") rc=$rc"
  exit 0
}

# ---------------------------------------------------------------- start / restart
launch() {
  local d="$1"
  if [ "$(reconcile "$d")" = "RUNNING" ]; then die "job $(basename "$d") is already running"; fi
  # clear the previous run's result so wait/status never read a stale DONE or FAIL
  rm -f "$d/pid" "$d/state" "$d/rc" "$d/ended" "$d/.done" "$d/.fail" "$d/stopped" "$d/timedout"
  perl -MPOSIX -e 'POSIX::setsid(); exec @ARGV' -- nohup "$SELF" _run "$d" > /dev/null 2>&1 < /dev/null &
  # wait briefly for the runner to publish its pid, so 'status' is truthful straight away
  local i=0; while [ ! -s "$d/pid" ] && [ $i -lt 20 ]; do sleep 0.1; i=$(( i + 1 )); done
  echo "STARTED $(basename "$d") pid=$(cat "$d/pid" 2>/dev/null || echo ?) log=$d/log"
}

cmd_start() {
  local on_done="" retry=0 backoff=60 timeout=0 keepawake=0 notifyflag=0 name=""
  while [ $# -gt 0 ]; do
    case "$1" in
      --on-done) [ $# -ge 2 ] || die "--on-done needs a value"; on_done="${2:-}"; shift 2;;
      --retry) [ $# -ge 2 ] || die "--retry needs a value"; retry="${2:-0}"; shift 2;;
      --backoff) [ $# -ge 2 ] || die "--backoff needs a value"; backoff="${2:-60}"; shift 2;;
      --timeout) [ $# -ge 2 ] || die "--timeout needs a value"; timeout="${2:-0}"; shift 2;;
      --keep-awake) keepawake=1; shift;;
      --notify) notifyflag=1; shift;;
      --) shift; break;;
      -*) die "unknown option $1";;
      *) if [ -z "$name" ]; then name="$1"; shift; else die "unexpected argument '$1' (put the command after --)"; fi;;
    esac
  done
  [ -n "$name" ] || die "usage: bgjob.sh start [opts] NAME -- CMD [ARGS...]"
  [ $# -gt 0 ] || die "no command given after --"
  case "$retry$backoff$timeout" in *[!0-9]*) die "--retry/--backoff/--timeout take whole numbers";; esac
  local d; d="$(jobdir "$name")" || exit 2
  if [ -d "$d" ] && [ "$(reconcile "$d")" = "RUNNING" ]; then die "job $name is already running"; fi
  mkdir -p "$d" || die "cannot create $d"
  rm -f "$d/log" "$d/summary" "$d/on_done.log" "$d/cpid"
  { echo '#!/usr/bin/env bash'; printf 'cd %q || exit 1\n' "$PWD"; printf 'exec'; printf ' %q' "$@"; echo; } > "$d/cmd.sh"
  printf '%s' "$on_done" > "$d/on_done"
  echo "$retry" > "$d/opt_retry"; echo "$backoff" > "$d/opt_backoff"; echo "$timeout" > "$d/opt_timeout"
  echo "$keepawake" > "$d/opt_keepawake"; echo "$notifyflag" > "$d/opt_notify"
  launch "$d"
}

cmd_restart() { local d; d="$(jobdir "${1:-}")" || exit 2; [ -f "$d/cmd.sh" ] || die "no such job ${1:-}"; rm -f "$d/log" "$d/summary" "$d/on_done.log"; launch "$d"; }

# ---------------------------------------------------------------- wait / status / result / list / stop
cmd_wait() {
  local name="${1:-}" poll=5; shift || true
  [ "${1:-}" = "--poll" ] && poll="${2:-5}"
  local d; d="$(jobdir "$name")" || exit 2; [ -d "$d" ] || die "no such job $name"
  local st
  while :; do
    st="$(reconcile "$d")"
    [ "$st" != "RUNNING" ] && break
    sleep "$poll"
  done
  # let the on_done hook finish writing its line (it runs after the state flips)
  local i=0; while [ -s "$d/on_done" ] && ! grep -q '^on_done rc=' "$d/summary" 2>/dev/null && [ "$st" != "LOST" ] && [ $i -lt 600 ]; do sleep 1; i=$(( i + 1 )); done
  echo "WATCH-$(status_line "$d" | cut -d' ' -f1) $(status_line "$d" | cut -d' ' -f2-)"
  [ "$st" = "DONE" ]
}

cmd_status() { local d; d="$(jobdir "${1:-}")" || exit 2; [ -d "$d" ] || die "no such job ${1:-}"; status_line "$d"; }

cmd_result() {
  local d n="${2:-15}"; d="$(jobdir "${1:-}")" || exit 2; [ -d "$d" ] || die "no such job ${1:-}"
  case "$n" in *[!0-9]*) n=15;; esac
  status_line "$d"; [ -s "$d/on_done.log" ] && { echo "--- on_done.log (tail)"; tail -n 5 "$d/on_done.log"; }
  echo "--- log (last $n lines)"; tail -n "$n" "$d/log" 2>/dev/null
}

cmd_list() {
  [ -d "$HOME_DIR" ] || { echo "(no jobs)"; return 0; }
  local d any=0
  for d in "$HOME_DIR"/*/; do [ -f "${d}cmd.sh" ] && { status_line "${d%/}"; any=1; }; done
  [ $any -eq 1 ] || echo "(no jobs)"
}

cmd_stop() {
  local d; d="$(jobdir "${1:-}")" || exit 2; [ -d "$d" ] || die "no such job ${1:-}"
  [ "$(reconcile "$d")" = "RUNNING" ] || { status_line "$d"; return 0; }
  : > "$d/stopped"
  local cpid; cpid="$(cat "$d/cpid" 2>/dev/null || true)"
  [ -n "$cpid" ] && kill -TERM -- "-$cpid" 2>/dev/null
  sleep 1; [ -n "$cpid" ] && kill -KILL -- "-$cpid" 2>/dev/null
  local i=0; while [ "$(reconcile "$d")" = "RUNNING" ] && [ $i -lt 30 ]; do sleep 0.5; i=$(( i + 1 )); done
  status_line "$d"
}

case "${1:-}" in
  start) shift; cmd_start "$@";;
  restart) shift; cmd_restart "$@";;
  wait) shift; cmd_wait "$@";;
  status) shift; cmd_status "$@";;
  result) shift; cmd_result "$@";;
  list) cmd_list;;
  stop) shift; cmd_stop "$@";;
  _run) cmd_run "$2";;
  -h|--help|help|"") sed -n '2,26p' "$SELF" | sed 's/^# \{0,1\}//'; exit 0;;
  *) die "unknown command '$1' (try: bgjob.sh help)";;
esac
