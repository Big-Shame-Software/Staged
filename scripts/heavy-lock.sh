#!/bin/bash
# The Mac's shared heavy-job lock (a folder at /private/tmp/staged-heavy.lock; ReelBacklot's busy check reads it).
#   heavy-lock.sh run [--job NAME] [--timeout SECONDS] [--busy-line PREFIX] -- COMMAND [ARGS...]
#       waits for the lock, takes it, runs COMMAND with it held, always releases it, exits with COMMAND's status.
#       Exit 75 if the lock isn't free within the timeout (default 3600 seconds).
#   heavy-lock.sh status     prints the holder or "free", and the load average. Exit 0.
#   heavy-lock.sh holder-pid prints the PID in the lock's readable owner file (nothing if none). Exit 0.
#   heavy-lock.sh holder-id  prints "pid|started" of that owner (nothing if none). Exit 0.
# COMMAND runs in its own process group. INT, TERM, HUP or QUIT sent to the helper goes to that whole group (then TERM
# after 1 s and KILL after 10 s if anything is left); the lock is released only after the group is gone.
# Exit 130 / 143 / 129 / 131.
# The holder's "pid|started" is put in STAGED_HEAVY_LOCK_OWNER for COMMAND, so a child that finds it matching the
# lock's owner knows the lock is already held for it (gate.sh --no-lock). A hand-made lock without owner.json can't
# be used that way.
# The lock folder holds owner.json (format staged-heavy-lock/1: job, pid, started, dir, since). A lock is cleared
# automatically only when owner.json is valid with pid and started, and that PID is not running or its start time
# differs (PID reused). If the process can't be checked, or anything else is unclear, the lock counts as live: the
# helper waits, then gives up at the timeout. A folder with only a plain `owner` file (an old hand-made lock) is
# described as such and never cleared.
# A command that reads the terminal gets an error at once instead
# of stopping (TTIN and TTOU are ignored for it). The helper is never handed the terminal.
# Limits: a signal between the mkdir and the helper noting that it holds the lock can leave an empty lock folder; it
# has no owner file, so it is never cleared automatically. SIGKILL of the helper itself leaves its COMMAND running
# without the lock; the next taker then clears the lock as stale (its owner process is gone).
# STAGED_HEAVY_LOCK_PATH points the lock elsewhere, and STAGED_HEAVY_LOCK_TIMEOUT sets the default timeout. Tests only.
# Bash (3.2 is fine) plus the system python3 (only to read the small owner file). No process-table searching.
set -u
export LC_ALL=C
LOCK="${STAGED_HEAVY_LOCK_PATH:-/private/tmp/staged-heavy.lock}"
OWNER="$LOCK/owner.json"
FORMAT="staged-heavy-lock/1"
SEP=$'\x1f'
HELD=0

started_of() { ps -o lstart= -p "$1" 2>/dev/null | sed 's/^ *//; s/ *$//'; }
say() { echo "heavy-lock: $*" >&2; }

# read_owner: sets O_STATE = free | nofile | old | bad | ok; and O_JOB O_PID O_STARTED O_SINCE when ok, O_TEXT when old.
read_owner() {
    O_STATE=free; O_JOB=; O_PID=; O_STARTED=; O_SINCE=; O_TEXT=
    [ -d "$LOCK" ] || return 0
    if [ ! -r "$OWNER" ]; then
        if [ -r "$LOCK/owner" ]; then
            O_STATE=old
            O_TEXT=$(head -n 1 "$LOCK/owner" 2>/dev/null | tr -d '[:cntrl:]' | sed 's/^ *//; s/ *$//' | cut -c1-80)
        else
            O_STATE=nofile
        fi
        return 0
    fi
    local out
    out=$(python3 -I -c '
import json, sys, re
try:
    d = json.load(open(sys.argv[1]))
    assert d["format"] == "staged-heavy-lock/1"
    pid, st = d["pid"], d["started"]
    assert type(pid) is int and pid > 0 and isinstance(st, str) and st.strip()
    one = lambda v: re.sub(r"[\x00-\x1f\x7f]", " ", str(v))
    sys.stdout.write("\x1f".join([str(pid), one(st), one(d.get("job", "?")), one(d.get("since", "?"))]))
except Exception:
    sys.exit(1)
' "$OWNER" 2>/dev/null) || { O_STATE=bad; return 0; }
    IFS="$SEP" read -r O_PID O_STARTED O_JOB O_SINCE <<< "$out"
    O_STATE=ok
}

describe() {
    case "$O_STATE" in
        ok) echo "$O_JOB, process $O_PID, since $O_SINCE" ;;
        nofile) echo "an owner with no readable owner file" ;;
        old) echo "an old-style hand-made lock (its owner file says: $O_TEXT)" ;;
        bad) echo "an owner whose owner file is unreadable or in another format" ;;
        free) echo "nobody" ;;
    esac
}

# is_stale: true only when the owner file is valid and its process is gone or has a different start time.
# A process that exists but can't be read by ps counts as live.
is_stale() {
    [ "$O_STATE" = ok ] || return 1
    local err now
    err=$(kill -0 "$O_PID" 2>&1) && err=""
    if [ -n "$err" ]; then
        case "$err" in *"No such process"*) return 0 ;; *) return 1 ;; esac   # e.g. not permitted: alive
    fi
    now=$(started_of "$O_PID")
    [ -z "$now" ] && return 1          # alive but ps said nothing: can't prove it stale
    [ "$now" != "$O_STARTED" ]
}

# clear_stale: under a short mutex, re-check and remove a provably stale lock.
# Returns 0 only when the lock folder is really gone; 2 when the lock changed under us; 1 otherwise.
CLEAR_FAIL_SAID=0
clear_stale() {
    local mx="$LOCK.clearing"
    if ! mkdir "$mx" 2>/dev/null; then
        # a clearer that died inside its few milliseconds leaves the mutex; drop one older than a minute
        if [ -n "$(find "$mx" -maxdepth 0 -mmin +1 2>/dev/null)" ]; then rmdir "$mx" 2>/dev/null; fi
        return 1
    fi
    local rc=2 who
    read_owner
    if is_stale; then
        who=$(describe)
        rm -r "$LOCK" 2>/dev/null
        if [ ! -e "$LOCK" ]; then
            say "cleared a stale lock left by $who (that process is gone or its PID was reused)"
            rc=0
        else
            if [ "$CLEAR_FAIL_SAID" = 0 ]; then
                say "couldn't remove the stale lock left by $who; treating it as held"
                CLEAR_FAIL_SAID=1
            fi
            rc=1
        fi
    fi
    rmdir "$mx" 2>/dev/null
    return $rc
}

job_dir() {
    case "$PWD" in
        */BigShame/*) echo "${PWD#*/BigShame/}" ;;
        */BigShame) echo "." ;;
        *) echo "?" ;;
    esac
}

clean() { printf %s "$1" | tr -d '"\\' | tr -d '[:cntrl:]'; }

write_owner() {
    local tmp="$LOCK.owner.$$"
    printf '{"job": "%s", "pid": %d, "since": "%s", "started": "%s", "dir": "%s", "format": "%s"}\n' \
        "$(clean "$JOB")" "$$" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(started_of $$)" \
        "$(clean "$(job_dir)")" "$FORMAT" > "$tmp" && mv "$tmp" "$OWNER" || { rm -f "$tmp"; return 1; }
}

release() {
    rm -f "$LOCK.owner.$$"
    [ "$HELD" = 1 ] || return 0
    HELD=0
    read_owner
    if [ "$O_STATE" = ok ] && [ "$O_PID" = "$$" ] && [ "$O_STARTED" = "$(started_of $$)" ]; then
        rm -r "$LOCK"
    else
        # we made the folder but the owner file isn't (or isn't yet) ours: remove it only if it is empty
        rmdir "$LOCK" 2>/dev/null
    fi
}

# stop_group SIGNAL: send SIGNAL to the command's whole process group and wait for the group to end. A watcher sends
# TERM after 1 s (a plain background job under a non-interactive bash ignores INT) and KILL after 10 s. `wait` reaps
# the command at once when it exits, so a cooperative group is gone in well under a second. A second signal while stopping is ignored.
STOPPING=0
stop_group() {
    local sig="$1" w n=0
    if [ "$STOPPING" = 1 ]; then
        # a second signal while a stop is under way: kill the group at once, and still return only once it is gone
        [ -n "$CHILD" ] || return 0
        kill -KILL -- "-$CHILD" 2>/dev/null
        while [ $n -lt 50 ] && kill -0 -- "-$CHILD" 2>/dev/null; do sleep 0.1; n=$((n + 1)); done
        return 0
    fi
    STOPPING=1
    # a signal can land between the fork and `CHILD=$!`; bash has set $! to the new job by then
    if [ -z "$CHILD" ] && [ "$SPAWNING" = 1 ] && [ -n "$!" ] && [ "$!" != "$LASTBG" ]; then CHILD=$!; fi
    [ -n "$CHILD" ] || return 0
    kill -"$sig" -- "-$CHILD" 2>/dev/null
    ( sleep 1; kill -TERM -- "-$CHILD" 2>/dev/null; sleep 9; kill -KILL -- "-$CHILD" 2>/dev/null ) >/dev/null 2>&1 </dev/null &
    w=$!
    wait "$CHILD" 2>/dev/null
    while [ $n -lt 100 ] && kill -0 -- "-$CHILD" 2>/dev/null; do sleep 0.1; n=$((n + 1)); done
    kill -0 -- "-$CHILD" 2>/dev/null && { kill -KILL -- "-$CHILD" 2>/dev/null; sleep 0.2; }
    kill "$w" 2>/dev/null
    return 0
}
CHILD=""; SPAWNING=0; LASTBG=""

cmd_run() {
    JOB="job"; local timeout_s="${STAGED_HEAVY_LOCK_TIMEOUT:-3600}" busy_prefix=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --job) JOB="$2"; shift 2 ;;
            --timeout) timeout_s="$2"; shift 2 ;;
            --busy-line) busy_prefix="$2"; shift 2 ;;
            --) shift; break ;;
            *) say "unknown option $1"; exit 2 ;;
        esac
    done
    [ $# -gt 0 ] || { say "run needs a command after --"; exit 2; }
    local t0 last_said=-1 now nap left rc
    case "$timeout_s" in ''|*[!0-9]*) say "bad --timeout (whole seconds)"; exit 2 ;; esac
    t0=$SECONDS
    trap release EXIT
    trap 'exit 143' TERM
    trap 'exit 130' INT
    trap 'exit 129' HUP
    trap 'exit 131' QUIT
    while true; do
        if mkdir "$LOCK" 2>/dev/null; then
            HELD=1
            write_owner || { say "couldn't write the owner file"; exit 1; }
            break
        fi
        read_owner
        nap=5
        if is_stale; then
            clear_stale; rc=$?
            [ $rc -eq 0 ] && continue          # really gone: take it now
            [ $rc -eq 2 ] && nap=1             # it changed under us: look again soon
        fi
        now=$((SECONDS - t0))
        if [ "$now" -ge "$timeout_s" ]; then
            read_owner
            say "gave up after ${timeout_s} s: the lock is held by $(describe)"
            [ -n "$busy_prefix" ] && echo "$busy_prefix (held by $(describe))"
            exit 75
        fi
        if [ "$last_said" -lt 0 ] || [ $((now - last_said)) -ge 300 ]; then
            say "waiting for the shared heavy-job lock, held by $(describe) (gives up after ${timeout_s} s)"
            last_said=$now
        fi
        left=$((timeout_s - now))
        [ "$left" -lt "$nap" ] && nap=$left
        sleep "$nap" &      # in the background plus wait, so a signal is handled at once
        LASTBG=$!
        wait $!
    done
    export STAGED_HEAVY_LOCK_OWNER="$$|$(started_of $$)"
    # The command gets its own process group (job control), so a signal can reach it and everything under it, and
    # so it doesn't inherit the ignored SIGINT of a plain background job. Being in the background of the terminal, a
    # read from the terminal would stop it (SIGTTIN) and hang while the lock is held; with TTIN and TTOU ignored the
    # read fails at once (EIO) instead. Pipes and files given as stdin work as usual. The terminal is never handed over.
    # The stop-the-group traps are in place before the command starts, so a signal can't release the lock under it.
    trap 'stop_group TERM; exit 143' TERM
    trap 'stop_group INT; exit 130' INT
    trap 'stop_group HUP; exit 129' HUP
    trap 'stop_group QUIT; exit 131' QUIT
    trap '' TTIN TTOU
    SPAWNING=1
    set -m
    "$@" <&0 &
    CHILD=$!
    set +m
    SPAWNING=0
    wait "$CHILD"
    exit $?
}

cmd_status() {
    read_owner
    if [ "$O_STATE" = free ]; then echo "free"; else
        echo "held by $(describe)"
        is_stale && echo "(that process is gone: the next taker clears this lock)"
    fi
    echo "load average: $(sysctl -n vm.loadavg | tr -d '{}' | sed 's/^ *//; s/ *$//')"
    exit 0
}

cmd_holder_pid() { read_owner; [ "$O_STATE" = ok ] && echo "$O_PID"; exit 0; }
cmd_holder_id() { read_owner; [ "$O_STATE" = ok ] && echo "$O_PID|$O_STARTED"; exit 0; }

sub="${1:-}"; [ $# -gt 0 ] && shift
case "$sub" in
    run) cmd_run "$@" ;;
    status) cmd_status ;;
    holder-pid) cmd_holder_pid ;;
    holder-id) cmd_holder_id ;;
    *) echo "usage: heavy-lock.sh run [--job NAME] [--timeout SECONDS] [--busy-line PREFIX] -- COMMAND... | status | holder-pid | holder-id" >&2; exit 2 ;;
esac
