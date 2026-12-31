#!/bin/bash
# The Mac's shared heavy-job lock: two slots, each a folder. Slot 1 is /private/tmp/staged-heavy.lock (ReelBacklot's
# busy check and other projects' scripts read it); slot 2 is /private/tmp/staged-heavy-2.lock, same mechanics and the
# same owner.json. The Mac-wide rule (owner-approved 2026-12-30, D-0099):
#   one slot  (--slots one, the default): builds, gates, correctness tests, exports, identity renders; at a 5-minute
#             load under 40. Takes whichever slot is free, slot 1 first.
#   both slots (--slots both): timing-sensitive checks and big-memory jobs; at a load under 20. Takes slot 1, then
#             slot 2, and holds slot 1 while it waits for slot 2 (so one-slot jobs can't take slot 1 from under it).
#             While it waits it keeps a file, wants-slot-2, in slot 1's folder beside owner.json (owner.json is
#             unchanged); a one-slot job that finds slot 1 held with that file leaves slot 2 alone and waits. The file
#             goes with the folder when slot 1 is released or cleared as stale.
#             Nobody ever holds slot 2 while waiting for slot 1, so there is no deadlock. Order is always 1 then 2.
# DotLift's priority file, /private/tmp/staged-heavy.priority (D-0100): DotLift's session writes it by hand while it has
# heavy work running or queued, and removes it itself. While it exists, `run` takes no free slot (in either mode,
# including a both-slots job's slot 2 while it holds slot 1): it waits, re-checking on every poll, inside the same
# timeout (exit 75 as ever), and prints one line saying so. A job that already holds its slots and is running is never
# touched. This script never writes, moves or deletes the file. The file's text is opaque; if a line says `pid: N` or
# `pid=N` and that process is gone, one warning is printed and the job keeps waiting (the file is never cleared).
# The load figures are working rules for the person or session starting the job; this script only prints the load.
#   heavy-lock.sh run [--job NAME] [--timeout SECONDS] [--busy-line PREFIX] [--slots one|both] -- COMMAND [ARGS...]
#       waits for the slot(s), takes them, runs COMMAND with them held, always releases them, exits with COMMAND's status.
#       Exit 75 if the slot(s) aren't free within the timeout (default 3600 seconds), which covers the whole wait.
#   heavy-lock.sh status     prints slot 1's holder or "free" (as before), then "slot 2: free" or "slot 2: held by ...",
#                            then "priority file: absent" or "priority file: present (first line: ...)", then the
#                            load average. Exit 0.
#   heavy-lock.sh holder-pid prints the PID in slot 1's readable owner file (nothing if none), exactly as before the
#                            second slot existed. Exit 0.
#   heavy-lock.sh holder-id  the same with "pid|started" in place of the PID.
#   holder-pid and holder-id take --slot 1 or --slot 2 (that slot only, unprefixed, nothing if none) or --all (slot 1's
#   value, then "slot 2: value" if slot 2 has an owner).
# COMMAND runs in its own process group. INT, TERM, HUP or QUIT sent to the helper goes to that whole group (then TERM
# after 1 s and KILL after 10 s if anything is left); the lock is released only after the group is gone.
# Exit 130 / 143 / 129 / 131.
# The holder's "pid|started" is put in STAGED_HEAVY_LOCK_OWNER for COMMAND, so a child that finds it matching the
# owner of either slot knows the lock is already held for it (gate.sh --no-lock). A both-slots job's two owner files
# carry the same pid and started. A hand-made lock without owner.json can't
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
# STAGED_HEAVY_PRIORITY_PATH points the priority file elsewhere. STAGED_HEAVY_LOCK_PATH points slot 1 elsewhere, STAGED_HEAVY_LOCK_PATH_2 points slot 2 elsewhere (set but empty:
# there is no slot 2, and --slots both is refused), and STAGED_HEAVY_LOCK_TIMEOUT sets the default timeout. Tests only.
# Bash (3.2 is fine) plus the system python3 (only to read the small owner file). No process-table searching.
set -u
export LC_ALL=C
LOCK1="${STAGED_HEAVY_LOCK_PATH:-/private/tmp/staged-heavy.lock}"
LOCK2="${STAGED_HEAVY_LOCK_PATH_2-/private/tmp/staged-heavy-2.lock}"
PRIORITY="${STAGED_HEAVY_PRIORITY_PATH:-/private/tmp/staged-heavy.priority}"
PRIO_SAID=0; PRIO_PID_SAID=0
FORMAT="staged-heavy-lock/1"
MARKER="wants-slot-2"   # a file in slot 1's folder, beside owner.json, while a both-slots job waits for slot 2
SEP=$'\x1f'
HELD=""         # the slots this helper holds, in the order taken: "", "1", "2" or "1 2"
LOCK="$LOCK1"; OWNER="$LOCK/owner.json"; SLOT=1
# use_slot N: point LOCK and OWNER (which the functions below use) at slot N.
use_slot() {
    SLOT="$1"
    if [ "$1" = 2 ]; then LOCK="$LOCK2"; else LOCK="$LOCK1"; fi
    OWNER="$LOCK/owner.json"
}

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

# release: let go of every slot held, slot 2 first, then slot 1.
release() {
    local s
    rm -f "$LOCK1.owner.$$"; [ -n "$LOCK2" ] && rm -f "$LOCK2.owner.$$"
    for s in 2 1; do
        case " $HELD " in *" $s "*) release_slot "$s" ;; esac
    done
    HELD=""
}
release_slot() {
    use_slot "$1"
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

# try_take N: take slot N if it is free (clearing a provably stale one first).
# Returns 0 taken, 1 busy, 2 busy but it changed under a clearer (look again soon).
try_take() {
    use_slot "$1"
    local rc
    while true; do
        if mkdir "$LOCK" 2>/dev/null; then
            HELD="${HELD:+$HELD }$1"
            write_owner || { say "couldn't write the owner file"; exit 1; }
            return 0
        fi
        read_owner
        if is_stale; then
            clear_stale; rc=$?
            [ $rc -eq 0 ] && continue          # really gone: take it now
            [ $rc -eq 2 ] && return 2
        fi
        return 1
    done
}

# priority_notes: the priority file exists. Say so once, and warn once if it names a pid that is not running.
# Read only: the file is never written, moved or deleted. The pid check is the stale-lock code's (kill -0, no names).
priority_notes() {
    local first pid err
    if [ "$PRIO_SAID" = 0 ]; then
        say "waiting for DotLift's priority file $PRIORITY to go (no slot is taken while it exists)"
        PRIO_SAID=1
    fi
    [ "$PRIO_PID_SAID" = 0 ] || return 0
    pid=$(grep -E -o -m1 '(^|[^[:alnum:]_])pid[[:space:]]*[:=][[:space:]]*[0-9]+' "$PRIORITY" 2>/dev/null | head -n 1 | sed -E 's/^[^0-9]*([0-9]+)$/\1/')
    [ -n "$pid" ] && [ "$pid" -gt 0 ] 2>/dev/null || return 0
    err=$(kill -0 "$pid" 2>&1) && err=""
    case "$err" in
        *"No such process"*)
            say "the priority file $PRIORITY names process $pid, which is not running; still waiting, and not clearing it. Tell the handover PM."
            PRIO_PID_SAID=1 ;;
    esac
}

# attempt: one pass over the slots this MODE needs. Returns 0 when everything needed is held. Sets NAP.
# one: slot 1, else slot 2. both: slot 1 (kept while waiting), then slot 2; slot 2 is never tried without slot 1.
attempt() {
    local s r
    NAP=5
    # DotLift's priority file: no free slot is taken while it exists (slots already held are kept)
    if [ -e "$PRIORITY" ]; then priority_notes; return 1; fi
    if [ "$MODE" = one ]; then
        for s in 1 2; do
            [ "$s" = 2 ] && [ -z "$LOCK2" ] && continue
            # a both-slots job holds slot 1 and waits for slot 2: leave slot 2 for it
            [ "$s" = 2 ] && [ -e "$LOCK1/$MARKER" ] && continue
            try_take "$s"; r=$?
            [ $r -eq 0 ] && return 0
            [ $r -eq 2 ] && NAP=1
        done
        return 1
    fi
    case " $HELD " in
        *" 1 "*) ;;
        *) try_take 1; r=$?; [ $r -eq 2 ] && NAP=1; [ $r -eq 0 ] || return 1 ;;
    esac
    : > "$LOCK1/$MARKER" 2>/dev/null       # "waiting for slot 2": one-slot jobs leave slot 2 alone
    try_take 2; r=$?; [ $r -eq 2 ] && NAP=1
    [ $r -eq 0 ] && rm -f "$LOCK1/$MARKER"
    [ $r -eq 0 ]
}

# blockers: who is in the way, for the messages. One slot 1 holder reads as it always did.
blockers() {
    local rest
    if [ -e "$PRIORITY" ]; then
        rest=$(slot_blockers)
        case "$rest" in "nobody"|"nobody; slot 2: nobody") rest="" ;; esac
        echo "DotLift's priority file ($PRIORITY)${rest:+; $rest}"
        return
    fi
    slot_blockers
}
slot_blockers() {
    local d1 d2
    if [ "$MODE" = both ] && case " $HELD " in *" 1 "*) true ;; *) false ;; esac; then
        use_slot 2; read_owner; echo "$(describe) (slot 2; this job already holds slot 1)"
        return
    fi
    use_slot 1; read_owner; d1=$(describe)
    if [ -e "$LOCK1/$MARKER" ]; then d1="$d1 (a both-slots job is waiting for slot 2, which is kept for it)"; fi
    if [ -n "$LOCK2" ]; then
        use_slot 2; read_owner; d2=$(describe)
        echo "$d1; slot 2: $d2"
    else
        echo "$d1"
    fi
}

cmd_run() {
    JOB="job"; MODE=one; local timeout_s="${STAGED_HEAVY_LOCK_TIMEOUT:-3600}" busy_prefix=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --job) JOB="$2"; shift 2 ;;
            --timeout) timeout_s="$2"; shift 2 ;;
            --busy-line) busy_prefix="$2"; shift 2 ;;
            --slots) MODE="$2"; shift 2 ;;
            --) shift; break ;;
            *) say "unknown option $1"; exit 2 ;;
        esac
    done
    [ $# -gt 0 ] || { say "run needs a command after --"; exit 2; }
    case "$MODE" in one|both) ;; *) say "bad --slots (one or both)"; exit 2 ;; esac
    [ "$MODE" = both ] && [ -z "$LOCK2" ] && { say "--slots both needs a slot 2"; exit 2; }
    local t0 last_said=-1 now nap left
    case "$timeout_s" in ''|*[!0-9]*) say "bad --timeout (whole seconds)"; exit 2 ;; esac
    t0=$SECONDS
    trap release EXIT
    trap 'exit 143' TERM
    trap 'exit 130' INT
    trap 'exit 129' HUP
    trap 'exit 131' QUIT
    while true; do
        attempt && break
        nap=$NAP
        now=$((SECONDS - t0))
        if [ "$now" -ge "$timeout_s" ]; then
            say "gave up after ${timeout_s} s: the lock is held by $(blockers)"
            [ -n "$busy_prefix" ] && echo "$busy_prefix (held by $(blockers))"
            exit 75
        fi
        if [ "$last_said" -lt 0 ] || [ $((now - last_said)) -ge 300 ]; then
            say "waiting for the shared heavy-job lock, held by $(blockers) (gives up after ${timeout_s} s)"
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
    use_slot 1; read_owner
    if [ "$O_STATE" = free ]; then echo "free"; else
        echo "held by $(describe)"
        is_stale && echo "(that process is gone: the next taker clears this lock)"
    fi
    if [ -n "$LOCK2" ]; then
        use_slot 2; read_owner
        if [ "$O_STATE" = free ]; then echo "slot 2: free"; else
            echo "slot 2: held by $(describe)"
            is_stale && echo "(slot 2: that process is gone: the next taker clears this lock)"
        fi
    fi
    if [ -e "$PRIORITY" ]; then
        echo "priority file: present (first line: $(head -n 1 "$PRIORITY" 2>/dev/null | tr -d '[:cntrl:]' | sed 's/^ *//; s/ *$//' | cut -c1-80))"
    else
        echo "priority file: absent"
    fi
    echo "load average: $(sysctl -n vm.loadavg | tr -d '{}' | sed 's/^ *//; s/ *$//')"
    exit 0
}

# holder_of KIND [--slot N | --all]: KIND pid or id. No option: slot 1 only, exactly as before the second slot.
# --slot N: that slot's value, bare. --all: slot 1's value bare, then slot 2's with a "slot 2: " prefix.
holder_of() {
    local kind="$1" only="" all=0; shift
    case "${1:-}" in
        --slot) only="${2:-}"; case "$only" in 1|2) ;; *) echo "usage: --slot 1 or 2" >&2; exit 2 ;; esac ;;
        --all) all=1 ;;
        "") only=1 ;;
        *) echo "usage: [--slot 1|2 | --all]" >&2; exit 2 ;;
    esac
    local s
    for s in 1 2; do
        [ -n "$only" ] && [ "$only" != "$s" ] && continue
        [ "$s" = 2 ] && [ -z "$LOCK2" ] && continue
        use_slot "$s"; read_owner
        [ "$O_STATE" = ok ] || continue
        local v="$O_PID"; [ "$kind" = id ] && v="$O_PID|$O_STARTED"
        if [ "$s" = 2 ] && [ "$all" = 1 ]; then echo "slot 2: $v"; else echo "$v"; fi
    done
    exit 0
}
cmd_holder_pid() { holder_of pid "$@"; }
cmd_holder_id() { holder_of id "$@"; }

sub="${1:-}"; [ $# -gt 0 ] && shift
case "$sub" in
    run) cmd_run "$@" ;;
    status) cmd_status ;;
    holder-pid) cmd_holder_pid "$@" ;;
    holder-id) cmd_holder_id "$@" ;;
    *) echo "usage: heavy-lock.sh run [--job NAME] [--timeout SECONDS] [--busy-line PREFIX] [--slots one|both] -- COMMAND... | status | holder-pid [--slot N|--all] | holder-id [--slot N|--all]" >&2; exit 2 ;;
esac
