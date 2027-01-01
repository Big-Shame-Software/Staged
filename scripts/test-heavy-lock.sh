#!/bin/bash
# Tests scripts/heavy-lock.sh in a scratch lock path (never the real lock). Prints one line per check and ends with
# "test-heavy-lock: PASS" or "FAIL". Takes about 2 minutes. HEAVY_LOCK_SCRIPT=path tests another copy (for mutations).
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
H="${HEAVY_LOCK_SCRIPT:-$ROOT/scripts/heavy-lock.sh}"
T="$(mktemp -d "${TMPDIR:-/tmp}/heavylock-test.XXXXXX")"
export STAGED_HEAVY_LOCK_PATH="$T/lock"
export STAGED_HEAVY_DRAIN_PATH="$T/drain"   # never the real drain; absent unless a check makes it
export STAGED_HEAVY_PRIORITY_PATH="$T/priority"   # never the real priority file; absent unless a check makes it
export STAGED_HEAVY_LOCK_PATH_2=""   # checks 1-13 are the one-slot tests: no slot 2. Section 14 gives it a path.
cleanup() {
    chmod -R u+rwx "$T" 2>/dev/null
    for f in "$T"/gc*.pid; do [ -f "$f" ] && kill -KILL "$(cat "$f")" 2>/dev/null; done
    rm -rf "$T"
}
trap cleanup EXIT
trap 'echo "test-heavy-lock: aborted"; exit 130' INT TERM
L="$STAGED_HEAVY_LOCK_PATH"
bad=0
ok()   { echo "ok   $1"; }
fail() { echo "FAIL $1"; bad=1; }
check() { if eval "$2"; then ok "$1"; else fail "$1"; fi; }
now() { python3 -I -c 'import time; print(time.time())'; }
waitfor() { local n=0; while ! eval "$1"; do sleep 0.1; n=$((n+1)); [ $n -gt 100 ] && return 1; done; }
holder_bg() {  # holder_bg SECONDS: a holder that sleeps; sets HPID to the helper's PID
    "$H" run --job holder -- sleep "$1" & HPID=$!
    waitfor "[ -f '$L/owner.json' ]"
}

# 1 holder runs a command and releases
"$H" run --job t1 -- true; code=$?
check "1 holder runs and releases" "[ $code -eq 0 ] && [ ! -e '$L' ]"
"$H" run --job t1 -- sh -c 'exit 7'; code=$?
check "1b the command's exit status passes through, lock released" "[ $code -eq 7 ] && [ ! -e '$L' ]"

# 2 three takers, one at a time
: > "$T/log"
for i in 1 2 3; do
    "$H" run --job "taker$i" -- sh -c "python3 -I -c 'import time;print(\"start $i\",time.time())' >> '$T/log'; sleep 2; python3 -I -c 'import time;print(\"end $i\",time.time())' >> '$T/log'" 2> "$T/err$i" &
done
wait
check "2 all three finished" "[ \$(grep -c '^end' '$T/log') -eq 3 ]"
check "2 no overlap" "python3 -I -c '
import sys
ev = sorted((float(l.split()[2]), l.split()[0]) for l in open(sys.argv[1]))
depth = 0
for _, k in ev:
    depth += 1 if k == \"start\" else -1
    assert depth <= 1
' '$T/log'"
check "2 lock gone" "[ ! -e '$L' ]"

# 3 timeout
holder_bg 30; H1=$HPID
t0=$(now); out=$("$H" run --timeout 5 --busy-line "BUSY" -- true 2>"$T/err3"); code=$?; t1=$(now)
el=$(python3 -I -c "print($t1-$t0)")
check "3 timeout exit 75 within ~6 s (took $el s)" "[ $code -eq 75 ] && python3 -I -c 'import sys; sys.exit(0 if float(sys.argv[1]) < 7 else 1)' $el"
check "3 names the holder" "grep -q 'holder, process $H1' '$T/err3' && echo '$out' | grep -q 'BUSY (held by holder, process $H1'"
# 4 SIGTERM releases through the trap
kill -TERM $H1; wait $H1 2>/dev/null
check "4 SIGTERM holder released the lock" "[ ! -e '$L' ]"

# 4a SIGKILL leaves a lock that the next taker clears
"$H" run --job victim -- bash -c "echo \$\$ > '$T/gc-victim.pid'; exec sleep 30" & V=$!
waitfor "[ -f '$L/owner.json' ]"
kill -KILL $V; wait $V 2>/dev/null
check "4a SIGKILL left a lock with an owner file" "[ -f '$L/owner.json' ]"
sleep 1
out=$("$H" run --job next -- echo ran 2>"$T/err4a"); code=$?
check "4a next taker cleared it, logged the old holder and ran" "[ $code -eq 0 ] && [ '$out' = ran ] && grep -q 'cleared a stale lock left by victim, process $V' '$T/err4a' && [ ! -e '$L' ]"
# the 30 s sleep left by the killed holder ends by itself

# 4b no owner file: never cleared
mkdir "$L"
"$H" run --timeout 1 -- true 2>"$T/err4b"; code=$?
check "4b no owner file: exit 75, says no readable owner, lock kept" "[ $code -eq 75 ] && grep -q 'no readable owner' '$T/err4b' && [ -d '$L' ]"
# 4c bad owner files
for body in 'not json' '{"format": "staged-heavy-lock/1", "pid": 999999, "job": "x"}' '{"format": "other/1", "pid": 999999, "started": "x"}' ''; do
    printf '%s\n' "$body" > "$L/owner.json"
    "$H" run --timeout 1 -- true 2>"$T/err4c"; code=$?
    check "4c bad owner file ($(printf %s "$body" | cut -c1-30)): exit 75, kept" "[ $code -eq 75 ] && [ -f '$L/owner.json' ]"
done
rm -r "$L"
# 4d reused PID: this shell's PID with a wrong start time
mkdir "$L"
printf '{"job": "old", "pid": %d, "since": "2020-01-01T00:00:00Z", "started": "Mon Jan  1 00:00:00 2001", "dir": "x", "format": "staged-heavy-lock/1"}\n' $$ > "$L/owner.json"
out=$("$H" run --job next -- echo ran 2>"$T/err4d"); code=$?
check "4d reused PID cleared, logged, ran" "[ $code -eq 0 ] && [ '$out' = ran ] && grep -q 'cleared a stale lock left by old, process $$' '$T/err4d'"
# 4e live owner with matching start time is not cleared
mkdir "$L"
st=$(LC_ALL=C ps -o lstart= -p $$ | sed 's/^ *//; s/ *$//')
printf '{"job": "live", "pid": %d, "since": "2020-01-01T00:00:00Z", "started": "%s", "dir": "x", "format": "staged-heavy-lock/1"}\n' $$ "$st" > "$L/owner.json"
"$H" run --timeout 1 -- true 2>"$T/err4e"; code=$?
check "4e live matching owner is waited for, exit 75, kept" "[ $code -eq 75 ] && [ -f '$L/owner.json' ] && grep -q 'live, process $$' '$T/err4e'"
rm -r "$L"

# 5 a holder doesn't remove a lock now owned by someone else
"$H" run --job mine -- sleep 3 & M=$!
waitfor "[ -f '$L/owner.json' ]"
printf '{"job": "other", "pid": %d, "since": "2020-01-01T00:00:00Z", "started": "%s", "dir": "x", "format": "staged-heavy-lock/1"}\n' $$ "$st" > "$L/owner.json"
wait $M
check "5 holder left another process's lock alone" "[ -f '$L/owner.json' ] && grep -q other '$L/owner.json'"
rm -r "$L"

# status, holder-pid and --no-lock handshake
check "status free" "'$H' status | head -1 | grep -qx free"
holder_bg 3; H2=$HPID
check "status names the holder" "'$H' status | grep -q 'held by holder, process $H2'"
check "holder-pid" "[ \"\$('$H' holder-pid)\" = $H2 ]"
wait $H2
# the child sees STAGED_HEAVY_LOCK_OWNER equal to the holder-pid
"$H" run --job env -- sh -c 'echo "$STAGED_HEAVY_LOCK_OWNER" > '"'$T/envowner'"'; '"'$H'"' holder-id > '"'$T/holderid'"
check "child gets STAGED_HEAVY_LOCK_OWNER = holder's pid|started" "[ -s '$T/envowner' ] && cmp -s '$T/envowner' '$T/holderid' && grep -q '|' '$T/envowner'"
# gate.sh --no-lock without the owner is refused; ReelBacklot-style folder check
"$ROOT/scripts/gate.sh" --no-lock >/dev/null 2>&1; code=$?
check "gate --no-lock without a holder is refused (exit 2)" "[ $code -eq 2 ]"
# gate BUSY with a held lock
holder_bg 20; H3=$HPID
out=$(STAGED_HEAVY_LOCK_TIMEOUT=3 "$ROOT/scripts/gate.sh" 2>/dev/null); code=$?
check "gate BUSY line and exit 75" "[ $code -eq 75 ] && echo '$out' | grep -q '^gate: BUSY (held by holder, process $H3'"
kill -TERM $H3; wait $H3 2>/dev/null

# 7 signals reach the whole process group (a grandchild), the lock is released, the exit code is 128+n, and it is quick
for sig in TERM INT HUP QUIT; do
    rm -f "$T/gc$sig.pid"
    set -m   # a background job of a script ignores SIGINT; job control gives the helper a normal one, as in a terminal
    "$H" run --job "sig$sig" -- bash -c "sleep 60 & echo \$! > '$T/gc$sig.pid'; wait" & G=$!
    set +m
    waitfor "[ -s '$T/gc$sig.pid' ]"
    gc=$(cat "$T/gc$sig.pid")
    t0=$(now); kill -$sig $G; wait $G; code=$?; t1=$(now)
    el=$(python3 -I -c "print(round($t1-$t0,1))")
    case $sig in TERM) want=143 ;; INT) want=130 ;; HUP) want=129 ;; QUIT) want=131 ;; esac
    check "7 $sig: grandchild dead, lock gone, exit $want (got $code), $el s (under 3)" "! kill -0 $gc 2>/dev/null && [ ! -e '$L' ] && [ $code -eq $want ] && python3 -I -c 'import sys; sys.exit(0 if float(sys.argv[1]) < 3 else 1)' $el"
    kill -KILL $gc 2>/dev/null
done
# 7b a command that ignores TERM (and whose child does too) is killed after the grace period
"$H" run --job stubborn -- bash -c "trap '' TERM; sleep 60 & echo \$! > '$T/gcK.pid'; while :; do sleep 1; done" & G=$!
waitfor "[ -s '$T/gcK.pid' ]"; gc=$(cat "$T/gcK.pid")
t0=$(now); kill -TERM $G; wait $G; t1=$(now)
el=$(python3 -I -c "print(round($t1-$t0,1))")
check "7b TERM-ignoring command is killed after the grace period ($el s, under 15), lock gone" "! kill -0 $gc 2>/dev/null && [ ! -e '$L' ] && python3 -I -c 'import sys; sys.exit(0 if float(sys.argv[1]) < 15 else 1)' $el"
# 7c the command is not started with SIGINT ignored
out=$("$H" run --job sigint -- bash -c 'trap "echo got-int; exit 0" INT; kill -INT $$; sleep 1; echo not-delivered')
check "7c the command can receive SIGINT" "[ '$out' = got-int ]"
# 7d a second signal during a stop: the lock is still held until the whole group is gone (here it ignores both)
"$H" run --job twice -- bash -c "trap '' INT TERM HUP; echo \$\$ > '$T/gcD.pid'; while :; do sleep 0.2; done" & G=$!
waitfor "[ -s '$T/gcD.pid' ]"; gc=$(cat "$T/gcD.pid")
kill -TERM $G; sleep 0.3; kill -HUP $G; sleep 0.3
held_or_gone=no; { ! kill -0 $gc 2>/dev/null || [ -e "$L" ]; } && held_or_gone=yes
wait $G
check "7d second signal mid-stop: lock never released while the group lives ($held_or_gone), group dead and lock gone after" "[ $held_or_gone = yes ] && ! kill -0 $gc 2>/dev/null && [ ! -e '$L' ]"
kill -KILL $gc 2>/dev/null

# 8 a stale lock that can't be removed: exit 75 at the timeout, "cleared" never logged, bounded time
mkdir -p "$L/sub"; touch "$L/sub/f"; chmod 500 "$L/sub"
printf '{"job": "gone", "pid": 999999, "since": "2020-01-01T00:00:00Z", "started": "Mon Jan  1 00:00:00 2001", "dir": "x", "format": "staged-heavy-lock/1"}\n' > "$L/owner.json"
t0=$(now); "$H" run --timeout 3 -- true 2>"$T/err8"; code=$?; t1=$(now)
el=$(python3 -I -c "print(round($t1-$t0,1))")
check "8 unremovable stale lock: exit 75 in $el s, 'cleared' never logged, says it couldn't remove" "[ $code -eq 75 ] && ! grep -q cleared '$T/err8' && grep -q \"couldn't remove\" '$T/err8' && python3 -I -c 'import sys; sys.exit(0 if float(sys.argv[1]) < 8 else 1)' $el"
chmod -R u+rwx "$L"; rm -rf "$L"
# 8b an orphaned fresh .clearing mutex with a stale lock: reaches the timeout without spinning
mkdir "$L" "$L.clearing"
printf '{"job": "gone", "pid": 999999, "since": "2020-01-01T00:00:00Z", "started": "Mon Jan  1 00:00:00 2001", "dir": "x", "format": "staged-heavy-lock/1"}\n' > "$L/owner.json"
t0=$(now); "$H" run --timeout 3 -- true 2>"$T/err8b" & P=$!
wait $P; code=$?; t1=$(now)
el=$(python3 -I -c "print(round($t1-$t0,1))")
check "8b orphan mutex: exit 75 in $el s, lock kept" "[ $code -eq 75 ] && [ -d '$L' ] && python3 -I -c 'import sys; sys.exit(0 if float(sys.argv[1]) < 8 else 1)' $el"
rm -rf "$L" "$L.clearing"

# 9 old-style hand-made lock: described, kept
mkdir "$L"; printf 'some-session: running a big thing\nsecond line\n' > "$L/owner"
"$H" run --timeout 1 -- true 2>"$T/err9"; code=$?
check "9 old-style lock: message, exit 75, kept" "[ $code -eq 75 ] && grep -q 'an old-style hand-made lock (its owner file says: some-session: running a big thing)' '$T/err9' && [ -f '$L/owner' ]"
rm -rf "$L"

# 10 gate.sh with a matching STAGED_HEAVY_LOCK_OWNER doesn't take the lock. It runs from a copy in a fake root whose
# StageCore is empty and whose `swift` is a stub that fails, so the gate stops at step 1 in a moment.
F="$T/fake"; mkdir -p "$F/scripts" "$F/StageCore" "$F/bin"
cp "$ROOT/scripts/gate.sh" "$ROOT/scripts/heavy-lock.sh" "$F/scripts/"
printf '#!/bin/sh\necho stub-swift-ran >> "%s/swift.log"\nexit 1\n' "$T" > "$F/bin/swift"; chmod +x "$F/bin/swift"
mkdir "$L"
printf '{"job": "caller", "pid": %d, "since": "2020-01-01T00:00:00Z", "started": "%s", "dir": "x", "format": "staged-heavy-lock/1"}\n' $$ "$st" > "$L/owner.json"
out=$(PATH="$F/bin:$PATH" STAGED_HEAVY_LOCK_OWNER="$$|$st" STAGED_HEAVY_LOCK_TIMEOUT=2 "$F/scripts/gate.sh" --no-lock 2>&1); code=$?
check "10 gate with matching owner skips the lock and runs (stub reached, FAIL at swift test)" "[ $code -eq 1 ] && echo '$out' | grep -q 'gate: FAIL at swift test' && [ -f '$T/swift.log' ] && grep -q caller '$L/owner.json'"
out=$(PATH="$F/bin:$PATH" STAGED_HEAVY_LOCK_OWNER="$$|wrong" STAGED_HEAVY_LOCK_TIMEOUT=2 "$F/scripts/gate.sh" 2>&1); code=$?
check "10b wrong start time: the gate waits and says BUSY (exit 75)" "[ $code -eq 75 ] && echo '$out' | grep -q 'gate: BUSY'"
out=$(PATH="$F/bin:$PATH" STAGED_HEAVY_LOCK_OWNER="$$|wrong" "$F/scripts/gate.sh" --no-lock 2>&1); code=$?
check "10c --no-lock with a mismatch is refused (exit 2)" "[ $code -eq 2 ]"
rm -rf "$L"

# 11 real-terminal checks (a pty): Ctrl-C, hang-up, and a command that reads the terminal
cat > "$T/pty.py" <<'PYEOF'
import os, pty, sys, time, signal, select
H, S = sys.argv[1], sys.argv[2]
os.environ["STAGED_HEAVY_LOCK_PATH"] = S + "/lock"
def alive(pid):
    try: os.kill(pid, 0); return True
    except ProcessLookupError: return False
    except PermissionError: return True
def run(name, cmd, action, wait=2.0):
    pidf = S + "/" + name + ".pid"
    if os.path.exists(pidf): os.remove(pidf)
    pid, fd = pty.fork()
    if pid == 0:
        os.execvp("/bin/bash", ["/bin/bash", "-c", cmd.replace("PIDF", pidf)])
    time.sleep(wait)
    try: gc = int(open(pidf).read())
    except Exception: gc = None
    t0 = time.time()
    if action == "ctrl-c": os.write(fd, b"\x03")
    elif action == "hup": os.close(fd); fd = None
    st = None
    for _ in range(150):
        r, s = os.waitpid(pid, os.WNOHANG)
        if r: st = s; break
        if fd is not None:
            try:
                if select.select([fd], [], [], 0)[0]: os.read(fd, 4096)
            except OSError: pass
        time.sleep(0.1)
    dt = time.time() - t0
    time.sleep(0.3)
    code = None if st is None else os.waitstatus_to_exitcode(st)
    print(f"{name} code={code} secs={dt:.1f} gcalive={int(bool(gc) and alive(gc))} lock={int(os.path.exists(S + '/lock'))}")
    if st is None: os.kill(pid, signal.SIGKILL); os.waitpid(pid, 0)
    if gc and alive(gc): os.kill(gc, signal.SIGKILL)
    if os.path.exists(S + "/lock"): os.system("rm -r '" + S + "/lock'")
    if fd is not None:
        try: os.close(fd)
        except OSError: pass
job = "bash -c 'sleep 60 & echo $! > PIDF; wait'"
run("ctrlc", f"exec {H} run --job t -- {job}", "ctrl-c")
run("nested", f"true | {H} run --job t -- {job}; echo done", "ctrl-c")
run("hup", f"exec {H} run --job t -- {job}", "hup")
run("tty", f"exec {H} run --job t -- bash -c 'echo $$ > PIDF; read x; echo got=$x'", "none", wait=3)
PYEOF
mkdir -p "$T/pty"
python3 -I "$T/pty.py" "$H" "$T/pty" > "$T/pty.out" 2>&1
field() { grep "^$1 " "$T/pty.out" | tr ' ' '\n' | grep "^$2=" | cut -d= -f2; }
under3() { python3 -I -c 'import sys; sys.exit(0 if float(sys.argv[1]) < 3 else 1)' "$1"; }
check "11 pty Ctrl-C: exit 130, grandchild gone, lock gone, quick ($(field ctrlc secs) s)" "[ \"\$(field ctrlc code)\" = 130 ] && [ \"\$(field ctrlc gcalive)\" = 0 ] && [ \"\$(field ctrlc lock)\" = 0 ] && under3 \$(field ctrlc secs)"
check "11 pty Ctrl-C through a pipeline: grandchild gone, lock gone, quick" "[ \"\$(field nested gcalive)\" = 0 ] && [ \"\$(field nested lock)\" = 0 ] && under3 \$(field nested secs)"
check "11 pty hang-up: exit 129, grandchild gone, lock gone" "[ \"\$(field hup code)\" = 129 ] && [ \"\$(field hup gcalive)\" = 0 ] && [ \"\$(field hup lock)\" = 0 ]"
check "11 pty terminal read: no hang (finished in $(field tty secs) s), lock gone" "[ -n \"\$(field tty code)\" ] && [ \"\$(field tty code)\" != None ] && [ \"\$(field tty lock)\" = 0 ] && under3 \$(field tty secs)"

# 12 a failed or silent ps never makes a live lock look stale (a stub ps on PATH prints nothing)
mkdir "$F/psbin" 2>/dev/null; printf '#!/bin/sh\nexit 1\n' > "$F/psbin/ps"; chmod +x "$F/psbin/ps"
mkdir "$L"
printf '{"job": "live", "pid": %d, "since": "2020-01-01T00:00:00Z", "started": "Mon Jan  1 00:00:00 2001", "dir": "x", "format": "staged-heavy-lock/1"}\n' $$ > "$L/owner.json"
PATH="$F/psbin:$PATH" "$H" run --timeout 1 -- true 2>"$T/err12"; code=$?
check "12 live PID, ps prints nothing: not cleared, exit 75" "[ $code -eq 75 ] && [ -f '$L/owner.json' ] && ! grep -q cleared '$T/err12'"
rm -rf "$L"
# (a live PID owned by another user, EPERM from kill -0, needs root to set up; not tested)

# 13 control characters, quotes and an empty --job leave owner.json valid and status on one holder line
for jobname in $'tab\there\x01"q\\' ''; do
    out=$("$H" run --job "$jobname" -- sh -c "python3 -I -c 'import json,sys; json.load(open(sys.argv[1]))' '$L/owner.json' && '$H' status | grep -c '^held by'")
    check "13 odd --job value: owner.json parses, status shows one holder line" "[ '$out' = 1 ]"
done

# 14 two slots (slot 2 at its own temporary path; never the real ones)
L2="$T/lock2"; export STAGED_HEAVY_LOCK_PATH_2="$L2"
live2() {  # live2 DIR JOB: a hand-written owner file naming this shell, which is alive
    mkdir -p "$1"
    printf '{"job": "%s", "pid": %d, "since": "2020-01-01T00:00:00Z", "started": "%s", "dir": "x", "format": "staged-heavy-lock/1"}\n' "$2" $$ "$st" > "$1/owner.json"
}
# 14a one-slot with slot 1 held takes slot 2
live2 "$L" s1
out=$("$H" run --job one -- sh -c "[ -f '$L2/owner.json' ] && grep -q '\"job\": \"one\"' '$L2/owner.json' && echo took2" 2>"$T/e14a"); code=$?
check "14a one-slot, slot 1 held: takes slot 2, releases it, leaves slot 1" "[ $code -eq 0 ] && [ '$out' = took2 ] && [ ! -e '$L2' ] && grep -q s1 '$L/owner.json'"
rm -r "$L"
# 14b one-slot, both free: takes slot 1
out=$("$H" run --job one -- sh -c "[ -f '$L/owner.json' ] && [ ! -e '$L2' ] && echo took1")
check "14b one-slot, both free: takes slot 1 only" "[ '$out' = took1 ] && [ ! -e '$L' ]"
# 14c one-slot with both held waits, then gives up with 75, naming both
live2 "$L" s1; live2 "$L2" s2
t0=$(now); out=$("$H" run --timeout 3 --busy-line BUSY -- true 2>"$T/e14c"); code=$?; t1=$(now)
el=$(python3 -I -c "print(round($t1-$t0,1))")
check "14c one-slot, both held: exit 75 in $el s, names both holders, both kept" "[ $code -eq 75 ] && grep -q 's1, process $$' '$T/e14c' && grep -q 'slot 2: s2, process $$' '$T/e14c' && echo '$out' | grep -q '^BUSY (held by s1' && [ -f '$L/owner.json' ] && [ -f '$L2/owner.json' ] && python3 -I -c 'import sys; sys.exit(0 if float(sys.argv[1]) < 7 else 1)' $el"
rm -r "$L" "$L2"
# 14d the negative test: a both-slots request waits while either slot is held
# slot 1 held
live2 "$L" s1
t0=$(now); "$H" run --job both --slots both --timeout 3 -- sh -c "echo RAN > '$T/ran14'" 2>"$T/e14d1"; code=$?; t1=$(now)
el=$(python3 -I -c "print(round($t1-$t0,1))")
check "14d1 both-slots, slot 1 held: waits ($el s), exit 75, never ran, slot 2 untouched, slot 1 kept" "[ $code -eq 75 ] && [ ! -e '$T/ran14' ] && [ ! -e '$L2' ] && grep -q s1 '$L/owner.json' && python3 -I -c 'import sys; sys.exit(0 if float(sys.argv[1]) >= 2.5 else 1)' $el"
rm -r "$L"
# slot 2 held (GL4, D-0101): the owner's test. A both-slots job holds NOTHING while it waits: slot 1 stays free, sampled
# several times during the wait (a poll's brief take-and-give-back of slot 1 is sampled at 0.1 s steps, so most samples
# see it absent; a held slot 1 for the whole wait, as before GL4, fails the "most samples" part)
live2 "$L2" s2
"$H" run --job both --slots both --timeout 12 -- sh -c "echo RAN > '$T/ran14'" 2>"$T/e14d2" & B=$!
sleep 1
seen_absent=0; seen_total=0
for i in 1 2 3 4 5 6 7 8 9 10; do
    seen_total=$((seen_total+1)); [ ! -e "$L" ] && seen_absent=$((seen_absent+1)); sleep 0.3
done
check "14d2 both-slots, slot 2 held: slot 1 stays free during the wait ($seen_absent of $seen_total samples absent), command not run, slot 2's holder kept" "[ $seen_absent -ge 9 ] && [ ! -e '$T/ran14' ] && grep -q s2 '$L2/owner.json'"
# a one-slot job takes slot 1 at once during the wait
out=$("$H" run --job intruder --timeout 3 -- sh -c "echo took1" 2>/dev/null); code=$?
check "14d2b a one-slot job takes slot 1 at once while the both-slots job waits" "[ $code -eq 0 ] && [ '$out' = took1 ]"
wait $B; code=$?
check "14d2c the both-slots job gave up with 75, holding nothing; slot 2's holder kept" "[ $code -eq 75 ] && [ ! -e '$L' ] && [ ! -e '$T/ran14' ] && grep -q s2 '$L2/owner.json'"
rm -r "$L2"
# both held
live2 "$L" s1; live2 "$L2" s2
"$H" run --job both --slots both --timeout 3 -- sh -c "echo RAN > '$T/ran14'" 2>"$T/e14d3"; code=$?
check "14d3 both-slots, both held: exit 75, never ran, both holders kept" "[ $code -eq 75 ] && [ ! -e '$T/ran14' ] && grep -q s1 '$L/owner.json' && grep -q s2 '$L2/owner.json'"
rm -r "$L" "$L2"
# 14e both-slots with both free takes both (same pid and started in each, as the child sees them) and releases both
out=$("$H" run --job both --slots both -- sh -c "echo \"\$STAGED_HEAVY_LOCK_OWNER\"; '$H' holder-id --slot 1; '$H' holder-id --slot 2; '$H' holder-id --all; grep -c staged-heavy-lock/1 '$L/owner.json' '$L2/owner.json'" 2>&1); code=$?
mine=$(printf '%s\n' "$out" | sed -n 1p)
check "14e both-slots takes both: env owner = slot 1's id = slot 2's id; releases both" "[ $code -eq 0 ] && [ \"\$(printf '%s\n' \"\$out\" | sed -n 2p)\" = \"\$mine\" ] && [ \"\$(printf '%s\n' \"\$out\" | sed -n 3p)\" = \"\$mine\" ] && [ \"\$(printf '%s\n' \"\$out\" | sed -n 4p)\" = \"\$mine\" ] && [ \"\$(printf '%s\n' \"\$out\" | sed -n 5p)\" = \"slot 2: \$mine\" ] && [ ! -e '$L' ] && [ ! -e '$L2' ]"
# on failure
"$H" run --job both --slots both -- sh -c 'exit 9'; code=$?
check "14f both-slots, failing command: exit 9 passes through, both released" "[ $code -eq 9 ] && [ ! -e '$L' ] && [ ! -e '$L2' ]"
# on a signal (the whole group goes; both released)
rm -f "$T/gc14.pid"
set -m
"$H" run --job both --slots both -- bash -c "sleep 60 & echo \$! > '$T/gc14.pid'; wait" & G=$!
set +m
waitfor "[ -s '$T/gc14.pid' ]"; gc=$(cat "$T/gc14.pid")
held_both=no; { [ -f "$L/owner.json" ] && [ -f "$L2/owner.json" ]; } && held_both=yes
kill -TERM $G; wait $G; code=$?
check "14g both-slots, TERM: held both ($held_both), exit 143, grandchild dead, both released" "[ $held_both = yes ] && [ $code -eq 143 ] && ! kill -0 $gc 2>/dev/null && [ ! -e '$L' ] && [ ! -e '$L2' ]"
kill -KILL $gc 2>/dev/null
# a TERM while waiting for slot 2 (slot 1 already held) releases slot 1
live2 "$L2" s2
set -m
"$H" run --job both --slots both --timeout 30 -- true 2>/dev/null & G=$!
set +m
sleep 1; kill -TERM $G; wait $G; code=$?
check "14h both-slots, TERM while waiting for slot 2: exit 143, slot 1 not held, slot 2's holder kept" "[ $code -eq 143 ] && [ ! -e '$L' ] && grep -q s2 '$L2/owner.json'"
rm -r "$L2"
# 14i order: a both-slots job never holds slot 2 without slot 1. Sample while it waits for a held slot 1, and
# while a one-slot job holds slot 1 and the both-job queues behind it.
live2 "$L" s1
"$H" run --job both --slots both --timeout 3 -- true 2>/dev/null & B=$!
viol=0; for i in 1 2 3 4 5 6 7 8; do sleep 0.3; [ -e "$L2" ] && viol=1; done; wait $B
check "14i both-slots waiting on slot 1 never touched slot 2" "[ $viol -eq 0 ]"
rm -r "$L"
# 14i2 (GL4) the same, sampled tightly: a sampler already spinning when the both-slots job starts sees slot 2's folder
# at no moment while slot 1 is held by someone else (a job that takes slot 2 first and gives it back would show)
live2 "$L" s1
rm -f "$T/hit14i2" "$T/stop14i2"
( while [ ! -e "$T/stop14i2" ]; do [ -e "$L2" ] && : > "$T/hit14i2"; sleep 0.002; done ) & SP=$!
sleep 0.2
"$H" run --job both --slots both --timeout 2 -- true 2>/dev/null; code=$?
: > "$T/stop14i2"; wait $SP
check "14i2 slot 1 held by another, slot 2 free: the both-slots job's one attempt never touched slot 2 (exit $code)" "[ $code -eq 75 ] && [ ! -e '$T/hit14i2' ] && [ ! -e '$L2' ]"
rm -r "$L"
# sampling a real take: slot 1's folder exists whenever slot 2's does
"$H" run --job both --slots both -- sh -c 'sleep 1' & B=$!
viol=0; seen2=0; n=0
while kill -0 $B 2>/dev/null && [ $n -lt 60 ]; do
    if [ -e "$L2" ]; then seen2=1; [ -e "$L" ] || viol=1; fi
    sleep 0.05; n=$((n+1))
done; wait $B
check "14j sampled while it ran: slot 2 held ($seen2) only ever alongside slot 1" "[ $seen2 -eq 1 ] && [ $viol -eq 0 ]"
# 14k slot 2 is released mid-wait: the both-slots job then takes both and runs
live2 "$L2" s2
"$H" run --job both --slots both --timeout 20 -- sh -c "echo RAN > '$T/ran14k'" 2>/dev/null & B=$!
sleep 1; [ ! -e "$T/ran14k" ] && rm -r "$L2"
wait $B; code=$?
check "14k slot 2 released mid-wait: the both-slots job took both, ran, released both" "[ $code -eq 0 ] && [ -f '$T/ran14k' ] && [ ! -e '$L' ] && [ ! -e '$L2' ]"
# 14l status, holder-pid, holder-id report both slots; slot 1 as before
live2 "$L" s1; live2 "$L2" s2
check "14l status: slot 1 line as before, then slot 2, then load" "'$H' status | sed -n 1p | grep -q '^held by s1, process $$' && '$H' status | grep -q '^slot 2: held by s2, process $$' && '$H' status | tail -1 | grep -q '^load average'"
check "14m holder-pid --all: slot 1 bare, slot 2 prefixed; --slot picks one bare" "[ \"\$('$H' holder-pid --all)\" = \"$$
slot 2: $$\" ] && [ \"\$('$H' holder-pid --slot 2)\" = $$ ] && [ \"\$('$H' holder-pid --slot 1)\" = $$ ]"
check "14n holder-id --all and --slot" "[ \"\$('$H' holder-id --slot 2)\" = '$$|$st' ] && [ \"\$('$H' holder-id --all | sed -n 2p)\" = 'slot 2: $$|$st' ]"
# 14n2 default output is byte-identical to what it was: slot 1 only, one line, with slot 2 held (slot 1 held, then free)
printf '%s\n' "$$" > "$T/want-pid"; printf '%s\n' "$$|$st" > "$T/want-id"
"$H" holder-pid > "$T/got-pid"; "$H" holder-id > "$T/got-id"
check "14n2 slot 1 and slot 2 held: holder-pid and holder-id print slot 1's line only, byte-identical to before" "cmp -s '$T/got-pid' '$T/want-pid' && cmp -s '$T/got-id' '$T/want-id'"
rm -r "$L"
"$H" holder-pid > "$T/got-pid"; "$H" holder-id > "$T/got-id"
check "14o slot 1 free, slot 2 held: default holder-pid and holder-id print nothing; status says slot 1 free; --all shows slot 2" "[ ! -s '$T/got-pid' ] && [ ! -s '$T/got-id' ] && [ \"\$('$H' status | sed -n 1p)\" = free ] && [ \"\$('$H' holder-pid --all)\" = 'slot 2: $$' ] && [ -z \"\$('$H' holder-id --slot 1)\" ]"
rm -r "$L2"
# 14o2 no reservation (GL4, D-0101): while a both-slots job waits for slot 2 it writes no wants-slot-2 marker and holds
# no slot, so a one-slot job takes slot 1 or slot 2 as it would anyway. Slot 2 held by s2, the both-job waiting:
live2 "$L2" s2
"$H" run --job both --slots both --timeout 20 -- sh -c "sleep 2" 2>/dev/null & B=$!
marker=no; for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do [ -e "$L/wants-slot-2" ] && marker=yes; sleep 0.1; done
check "14o2 both-slots waiting for slot 2: no wants-slot-2 marker is ever written (marker=$marker)" "[ $marker = no ]"
# the both-job waits with nothing held; a one-slot job holding slot 1 then slot 2 freed: the one-slot job may take slot 2
live2 "$L" s1; rm -r "$L2"
out=$("$H" run --job one --timeout 5 -- sh -c "echo took2" 2>/dev/null); code=$?
check "14o3 slot 2 free while a both-slots job waits (slot 1 held by s1): a one-slot job takes slot 2, no reservation" "[ $code -eq 0 ] && [ '$out' = took2 ]"
kill -TERM $B 2>/dev/null; wait $B 2>/dev/null
rm -rf "$L" "$L2"
# 14o5 the one-slot job with slot 1 held and slot 2 free takes slot 2 (as 14a)
live2 "$L" s1
out=$("$H" run --job one --timeout 5 -- sh -c "echo took2" 2>/dev/null); code=$?
check "14o5 slot 1 held, slot 2 free: a one-slot job takes slot 2" "[ $code -eq 0 ] && [ '$out' = took2 ]"
rm -rf "$L" "$L2"
# 14o6 TERM while waiting leaves nothing behind (slot 1 not held, no marker)
live2 "$L2" s2
set -m; "$H" run --job both --slots both --timeout 30 -- true 2>/dev/null & G=$!; set +m
sleep 1; kill -TERM $G; wait $G
check "14o6 TERM while waiting: nothing of the both-job left (no slot 1, no marker)" "[ ! -e '$L' ]"
rm -r "$L2"
mkdir "$L"; printf '{"job": "gone", "pid": 999999, "since": "2020-01-01T00:00:00Z", "started": "Mon Jan  1 00:00:00 2001", "dir": "x", "format": "staged-heavy-lock/1"}\n' > "$L/owner.json"; : > "$L/wants-slot-2"
"$H" run --job one -- sh -c "[ ! -e '$L/wants-slot-2' ] && echo ok" 2>/dev/null > "$T/o14o7"
check "14o7 a leftover marker from an old run is ignored: a stale slot 1 with one is cleared with it; the next job takes slot 1" "[ \"\$(cat '$T/o14o7')\" = ok ] && [ ! -e '$L' ]"
# 14p a stale slot 2 is cleared like a stale slot 1; a both-slots job takes it
mkdir "$L2"; printf '{"job": "gone", "pid": 999999, "since": "2020-01-01T00:00:00Z", "started": "Mon Jan  1 00:00:00 2001", "dir": "x", "format": "staged-heavy-lock/1"}\n' > "$L2/owner.json"
"$H" run --job both --slots both -- true 2>"$T/e14p"; code=$?
check "14p stale slot 2 cleared and taken by a both-slots job" "[ $code -eq 0 ] && grep -q 'cleared a stale lock left by gone, process 999999' '$T/e14p' && [ ! -e '$L2' ]"
# 14q usage errors
"$H" run --slots three -- true 2>/dev/null; c1=$?
STAGED_HEAVY_LOCK_PATH_2="" "$H" run --slots both -- true 2>/dev/null; c2=$?
check "14q bad --slots and both-without-slot-2 are refused (exit 2)" "[ $c1 -eq 2 ] && [ $c2 -eq 2 ]"
# 14r gate.sh --no-lock works with whichever slot the caller holds (fake root, stub swift as in 10)
for hold in 2 1; do
    rm -rf "$L" "$L2"
    if [ $hold = 2 ]; then live2 "$L2" caller; else live2 "$L" caller; fi
    out=$(PATH="$F/bin:$PATH" STAGED_HEAVY_LOCK_OWNER="$$|$st" STAGED_HEAVY_LOCK_TIMEOUT=2 "$F/scripts/gate.sh" --no-lock 2>&1); code=$?
    check "14r gate --no-lock with the holder in slot $hold: skips the lock and runs (stub reached)" "[ $code -eq 1 ] && echo '$out' | grep -q 'gate: FAIL at swift test'"
done
# the gate itself takes one slot: with slot 1 held it runs on slot 2 (stub swift reached, slot 2 held during it)
rm -rf "$L" "$L2"; live2 "$L" s1
printf '#!/bin/sh\nls "%s" >> "%s/slotsseen"\nexit 1\n' "$T" "$T" > "$F/bin/swift"; chmod +x "$F/bin/swift"
out=$(PATH="$F/bin:$PATH" STAGED_HEAVY_LOCK_TIMEOUT=5 "$F/scripts/gate.sh" 2>&1); code=$?
check "14s gate with slot 1 held takes slot 2 (one slot) and runs" "[ $code -eq 1 ] && echo '$out' | grep -q 'gate: FAIL at swift test' && grep -q '^lock2$' '$T/slotsseen' && [ ! -e '$L2' ] && grep -q s1 '$L/owner.json'"
rm -rf "$L" "$L2"

# 15 DotLift's priority file (a temporary path; the real one is never touched)
P="$STAGED_HEAVY_PRIORITY_PATH"
# 15a/b negative tests: file present, both slots free: nothing is taken, exit 75, the file is still there
printf 'dotlift: heavy work queued\n' > "$P"
for mode in one both; do
    rm -f "$T/ran15"
    t0=$(now); "$H" run --job prio --slots $mode --timeout 3 -- sh -c "echo RAN > '$T/ran15'" 2>"$T/e15$mode"; code=$?; t1=$(now)
    el=$(python3 -I -c "print(round($t1-$t0,1))")
    check "15 $mode-slot, priority file present, both slots free: exit 75 ($el s), no slot taken, never ran, file kept, one waiting line" "[ $code -eq 75 ] && [ ! -e '$L' ] && [ ! -e '$L2' ] && [ ! -e '$T/ran15' ] && [ -f '$P' ] && [ \"\$(cat '$P')\" = 'dotlift: heavy work queued' ] && [ \$(grep -c \"waiting for DotLift's priority file $P\" '$T/e15$mode') -eq 1 ] && python3 -I -c 'import sys; sys.exit(0 if float(sys.argv[1]) >= 2.5 else 1)' $el"
done
# 15c the file is removed mid-wait: the job then takes a slot and runs
rm -f "$T/ran15"
"$H" run --job prio --timeout 30 -- sh -c "echo RAN > '$T/ran15'" 2>/dev/null & B=$!
sleep 1.5; [ -e "$T/ran15" ] && early=yes || early=no; rm -f "$P"
t0=$(now); wait $B; code=$?; t1=$(now); el=$(python3 -I -c "print(round($t1-$t0,1))")
check "15c file removed mid-wait: not run before (early=$early), then takes a slot and runs ($el s after removal), releases" "[ $early = no ] && [ $code -eq 0 ] && [ -f '$T/ran15' ] && [ ! -e '$L' ] && [ ! -e '$L2' ] && python3 -I -c 'import sys; sys.exit(0 if float(sys.argv[1]) < 9 else 1)' $el"
# 15d a held slot stays held: a job that holds slot 1 when the file appears finishes normally and releases
"$H" run --job prio -- sh -c "sleep 3; echo done > '$T/done15d'" 2>/dev/null & B=$!
waitfor "[ -f '$L/owner.json' ]"; printf 'dotlift\n' > "$P"; sleep 0.5
held_during=no; [ -f "$L/owner.json" ] && held_during=yes
wait $B; code=$?
check "15d holder when the file appears: kept its slot ($held_during), finished (exit 0), released, file kept" "[ $held_during = yes ] && [ $code -eq 0 ] && [ -f '$T/done15d' ] && [ ! -e '$L' ] && [ -f '$P' ]"
rm -f "$P"
# 15e (GL4) with the priority file present a both-slots job takes neither slot: slot 1 free stays free, slot 2 free stays free
printf 'dotlift\n' > "$P"
"$H" run --job prio --slots both --timeout 40 -- sh -c "echo RAN > '$T/ran15e'" 2>/dev/null & B=$!
viol=0; for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do [ -e "$L" ] && viol=1; [ -e "$L2" ] && viol=1; sleep 0.3; done
still=no; kill -0 $B 2>/dev/null && still=yes
check "15e both-slots, file present, both free: takes neither (running=$still, held-seen=$viol), file kept" "[ $still = yes ] && [ $viol -eq 0 ] && [ ! -e '$T/ran15e' ] && [ -f '$P' ]"
rm -f "$P"; wait $B; code=$?
check "15e2 file removed: the both-slots job takes both, runs, releases both" "[ $code -eq 0 ] && [ -f '$T/ran15e' ] && [ ! -e '$L' ] && [ ! -e '$L2' ]"
# 15f stale pid in the file (pid: and pid= forms): warning once naming the pid, still waits, exit 75, file never cleared
for body in 'pid: 999999' 'dotlift pid=999999 queued'; do
    printf '%s\nline two\n' "$body" > "$P"; cp "$P" "$T/p.before"
    "$H" run --job prio --timeout 7 -- true 2>"$T/e15f"; code=$?
    check "15f stale pid ($body): exit 75, one warning naming it with 'handover PM', file untouched" "[ $code -eq 75 ] && [ \$(grep -c 'names process 999999, which is not running' '$T/e15f') -eq 1 ] && grep -q 'handover PM' '$T/e15f' && cmp -s '$P' '$T/p.before'"
done
# 15g a live pid, no pid, and an unparseable pid: honoured, no warning
for body in "pid: $$" 'just some text' 'pid: banana'; do
    printf '%s\n' "$body" > "$P"
    "$H" run --job prio --timeout 2 -- true 2>"$T/e15g"; code=$?
    check "15g file with '$body': honoured (exit 75), no stale-pid warning, file kept" "[ $code -eq 75 ] && ! grep -q 'not running' '$T/e15g' && [ -f '$P' ] && [ ! -e '$L' ]"
done
# 15h status
printf 'dotlift: queued heavy work\nsecond\n' > "$P"
check "15h status: priority line with the first line; slot lines unchanged; load last" "'$H' status | grep -qx 'priority file: present (first line: dotlift: queued heavy work)' && '$H' status | sed -n 1p | grep -qx free && '$H' status | sed -n 2p | grep -qx 'slot 2: free' && '$H' status | tail -1 | grep -q '^load average'"
rm -f "$P"
check "15h2 status: priority file absent" "'$H' status | grep -qx 'priority file: absent'"
# 15i gate.sh --no-lock is unaffected by the file; the gate goes through run --slots one (so it honours it)
live2 "$L" caller; printf 'dotlift\n' > "$P"
printf '#!/bin/sh\nexit 1\n' > "$F/bin/swift"; chmod +x "$F/bin/swift"
out=$(PATH="$F/bin:$PATH" STAGED_HEAVY_LOCK_OWNER="$$|$st" STAGED_HEAVY_LOCK_TIMEOUT=2 "$F/scripts/gate.sh" --no-lock 2>&1); code=$?
check "15i gate --no-lock with a matching owner still runs with the file present (stub reached)" "[ $code -eq 1 ] && echo '$out' | grep -q 'gate: FAIL at swift test'"
rm -rf "$L"
PATH="$F/bin:$PATH" STAGED_HEAVY_LOCK_TIMEOUT=2 "$F/scripts/gate.sh" > "$T/o15j" 2>&1; code=$?
check "15j the gate itself waits behind the file: BUSY naming it, exit 75, no slot taken" "[ $code -eq 75 ] && grep -q 'gate: BUSY (held by DotLift' '$T/o15j' && [ ! -e '$L' ] && [ ! -e '$L2' ]"
rm -f "$P"

# 16 the drain (GL4, D-0101): a both-slots job that waited longer than --drain-after writes a drain; temporary paths only
D="$STAGED_HEAVY_DRAIN_PATH"; rm -rf "$L" "$L2" "$D"
# 16a-d: a one-slot runner holds slot 1 (9 s); a both-job (drain after 2 s) waits; polls come every 5 s
"$H" run --job runner -- sleep 9 2>/dev/null & R=$!
waitfor "[ -f '$L/owner.json' ]"
"$H" run --job dr1 --slots both --drain-after 2 --timeout 40 -- sh -c "echo RAN > '$T/ran16'" 2>"$T/e16" & B=$!
sleep 1.5
check "16a before the threshold no drain exists" "[ ! -e '$D' ]"
waitfor "[ -f '$D/owner.json' ]"
check "16b after the threshold the drain exists: owner.json in staged-heavy-lock/1, job dr1" "grep -q 'staged-heavy-lock/1' '$D/owner.json' && grep -q '\"job\": \"dr1\"' '$D/owner.json'"
"$H" run --job intruder --timeout 2 -- sh -c "echo RAN > '$T/ran16i'" 2>"$T/e16i"; code=$?
check "16c live drain, slot 2 free: a new one-slot job takes no slot (exit 75), says it waits for a drain naming dr1" "[ $code -eq 75 ] && [ ! -e '$T/ran16i' ] && [ ! -e '$L2' ] && grep -q 'waiting for a drain' '$T/e16i' && grep -q 'dr1' '$T/e16i'"
"$H" run --job dr2 --slots both --drain-after 1 --timeout 2 -- true 2>/dev/null; code=$?
check "16d a second both-slots job writes no second drain (exit 75); the first drain is still dr1's" "[ $code -eq 75 ] && grep -q '\"job\": \"dr1\"' '$D/owner.json'"
check "16d2 status shows the drain with its job" "'$H' status | grep -q '^drain: present (dr1, process '"
wait $R; wait $B; code=$?
check "16e the running job finished untouched; the drain's owner then took both, ran, released; the drain is gone" "[ $code -eq 0 ] && [ -f '$T/ran16' ] && [ ! -e '$D' ] && [ ! -e '$L' ] && [ ! -e '$L2' ]"
check "16e2 status: drain absent" "'$H' status | grep -qx 'drain: absent'"
# 16f removed on timeout
live2 "$L2" s2
"$H" run --job dr3 --slots both --drain-after 1 --timeout 7 -- true 2>/dev/null; code=$?
check "16f timeout (exit 75): the drain it wrote is gone, slot 1 free, slot 2's holder kept" "[ $code -eq 75 ] && [ ! -e '$D' ] && [ ! -e '$L' ] && grep -q s2 '$L2/owner.json'"
# 16g removed on failure of the command (slot 2 freed mid-wait, then the command fails)
"$H" run --job dr4 --slots both --drain-after 1 --timeout 30 -- sh -c 'exit 9' 2>/dev/null & B=$!
waitfor "[ -f '$D/owner.json' ]"; rm -r "$L2"
wait $B; code=$?
check "16g command fails after the drain: exit 9, drain gone, both slots gone" "[ $code -eq 9 ] && [ ! -e '$D' ] && [ ! -e '$L' ] && [ ! -e '$L2' ]"
# 16h removed on a signal while waiting
live2 "$L2" s2
set -m; "$H" run --job dr5 --slots both --drain-after 1 --timeout 60 -- true 2>/dev/null & G=$!; set +m
waitfor "[ -f '$D/owner.json' ]"; kill -TERM $G; wait $G; code=$?
# Exit 143 and the drain gone are strict. Slot 1 may be absent, or left behind by the TERM landing inside a poll's brief
# take-and-give-back of slot 1: holding dr5's (now dead) owner, or empty (the documented mkdir-before-HELD window). Either
# leftover must be cleared by the next job (stale owner; empty and older than 60 s), which then runs. Anything else fails.
s1=absent; [ -d "$L" ] && { if [ -f "$L/owner.json" ]; then s1="owner $(grep -o '"job": "[^"]*"' "$L/owner.json" | head -n 1)"; elif [ -z "$(ls -A "$L")" ]; then s1=empty; else s1="other content: $(ls -A "$L" | tr '\n' ' ')"; fi; }
d16=gone; [ -e "$D" ] && d16=present
check "16h TERM while the drain exists: exit 143, drain gone (code=$code, drain=$d16, slot 1=$s1)" "[ $code -eq 143 ] && [ ! -e '$D' ] && case '$s1' in absent|empty|'owner \"job\": \"dr5\"') true ;; *) false ;; esac"
if [ "$s1" = empty ]; then touch -t "$(date -v-2M +%Y%m%d%H%M)" "$L"; fi
if [ "$s1" != absent ]; then
    out=$("$H" run --job after16h --timeout 10 -- echo ran 2>/dev/null); cc=$?
    check "16h2 the leftover slot 1 ($s1) is cleared by the next job, which runs" "[ $cc -eq 0 ] && [ '$out' = ran ] && [ ! -e '$L' ]"
fi
rm -rf "$L"    # slot 2's holder (s2) stays for 16i
# 16i the priority file beats the drain: the drain's owner takes nothing; the drain stays; then it runs when the file goes
"$H" run --job dr6 --slots both --drain-after 1 --timeout 60 -- sh -c "echo RAN > '$T/ran16p'" 2>/dev/null & B=$!
waitfor "[ -f '$D/owner.json' ]"; printf 'dotlift\n' > "$P"; rm -r "$L2"
sleep 7
still=no; kill -0 $B 2>/dev/null && still=yes
check "16i priority file present, slots free: the drain's owner takes nothing (running=$still), drain kept" "[ $still = yes ] && [ ! -e '$L' ] && [ ! -e '$L2' ] && [ -f '$D/owner.json' ] && [ ! -e '$T/ran16p' ]"
rm -f "$P"; wait $B; code=$?
check "16i2 file gone: it takes both, runs, drain gone" "[ $code -eq 0 ] && [ -f '$T/ran16p' ] && [ ! -e '$D' ]"
# 16j a drain whose owner is gone is cleared by the next job
mkdir "$D"; printf '{"job": "gone", "pid": 999999, "since": "2020-01-01T00:00:00Z", "started": "Mon Jan  1 00:00:00 2001", "dir": "x", "format": "staged-heavy-lock/1"}\n' > "$D/owner.json"
"$H" run --job one -- echo ok 2>"$T/e16j" >"$T/o16j"; code=$?
check "16j a drain with a dead owner is cleared (named in the message) and the one-slot job runs" "[ $code -eq 0 ] && [ \"\$(cat '$T/o16j')\" = ok ] && grep -q 'cleared a stale lock left by gone, process 999999' '$T/e16j' && [ ! -e '$D' ]"
# 16k --drain-after 0 never writes a drain
live2 "$L2" s2
"$H" run --job dr7 --slots both --drain-after 0 --timeout 8 -- true 2>/dev/null & B=$!
seen=no; for i in $(seq 1 30); do [ -e "$D" ] && seen=yes; sleep 0.3; done
wait $B; code=$?
check "16k --drain-after 0: no drain ever written (seen=$seen), exit 75" "[ $seen = no ] && [ $code -eq 75 ]"
rm -r "$L2"
# 16n a drain owned by another job, both slots free: a both-slots job takes neither (sampled, as 15e does)
live2 "$D" other
"$H" run --job dr8 --slots both --timeout 6 -- sh -c "echo RAN > '$T/ran16n'" 2>/dev/null & B=$!
viol=0; for i in $(seq 1 18); do [ -e "$L" ] && viol=1; [ -e "$L2" ] && viol=1; sleep 0.3; done
wait $B; code=$?
check "16n drain owned by another, both slots free: both-slots job takes neither (held-seen=$viol), exit 75, drain kept" "[ $viol -eq 0 ] && [ $code -eq 75 ] && [ ! -e '$T/ran16n' ] && grep -q other '$D/owner.json'"
rm -r "$D"
# 16o an empty drain folder (writer interrupted before owner.json): fresh one still blocks; one older than 60 s is cleared
mkdir "$D"
"$H" run --job one --timeout 3 -- true 2>/dev/null; code=$?
check "16o fresh empty drain folder still blocks (exit 75), not removed" "[ $code -eq 75 ] && [ -d '$D' ]"
check "16o2 status flags the empty drain folder" "'$H' status | grep -q 'drain folder has no owner file'"
touch -t "$(date -v-2M +%Y%m%d%H%M)" "$D"
"$H" run --job one -- echo ok 2>"$T/e16o" >"$T/o16o"; code=$?
check "16o3 empty drain folder 2 minutes old: cleared (named), the one-slot job runs" "[ $code -eq 0 ] && [ \"\$(cat '$T/o16o')\" = ok ] && grep -q 'cleared an empty lock folder' '$T/e16o' && [ ! -e '$D' ]"
# a non-empty folder without owner.json is never removed (rmdir only)
mkdir "$D"; : > "$D/stray"; touch -t "$(date -v-2M +%Y%m%d%H%M)" "$D"
"$H" run --job one --timeout 2 -- true 2>/dev/null; code=$?
check "16o4 old drain folder holding a stray file is not removed (rmdir only), still blocks" "[ $code -eq 75 ] && [ -e '$D/stray' ]"
rm -r "$D"
# 16p the same empty-folder rule for the slots (slot 1 and slot 2): an empty folder older than 60 s is cleared by rmdir and
# the job runs; a fresh one blocks; an old one holding anything is never removed. (Slot 1 is checked first, then slot 2
# with slot 1 held by a live owner so the one-slot job must use slot 2.)
old16() { touch -t "$(date -v-2M +%Y%m%d%H%M)" "$1"; }
for slot in 1 2; do
    if [ $slot = 1 ]; then X="$L"; live2 "$L2" s2; else X="$L2"; live2 "$L" s1; fi   # the other slot is held
    mkdir "$X"
    "$H" run --job one --timeout 3 -- true 2>/dev/null; code=$?
    check "16p$slot fresh empty slot $slot folder blocks (exit 75), not removed" "[ $code -eq 75 ] && [ -d '$X' ]"
    check "16p${slot}b status flags the empty slot $slot folder" "'$H' status | grep -q 'no owner file: the next taker clears this folder'"
    old16 "$X"
    out=$("$H" run --job one -- sh -c "[ -f '$X/owner.json' ] && echo took$slot" 2>"$T/e16p$slot"); code=$?
    check "16p${slot}c empty slot $slot folder 2 minutes old: cleared (named), the one-slot job takes slot $slot and runs" "[ $code -eq 0 ] && [ '$out' = took$slot ] && grep -q 'cleared an empty lock folder' '$T/e16p$slot' && [ ! -e '$X' ]"
    mkdir "$X"; : > "$X/.stray"; old16 "$X"
    "$H" run --job one --timeout 2 -- true 2>/dev/null; code=$?
    check "16p${slot}d old slot $slot folder holding a stray file is never removed, still blocks" "[ $code -eq 75 ] && [ -e '$X/.stray' ]"
    rm -rf "$L" "$L2"
done
# 16l a live drain by someone else shows in status; usage error
live2 "$D" other
check "16l status: drain present with job and age" "'$H' status | grep -Eq '^drain: present \(other, process $$, draining for [0-9?]+ s\)'"
rm -r "$D"
"$H" run --drain-after x -- true 2>/dev/null; code=$?
check "16m bad --drain-after refused (exit 2)" "[ $code -eq 2 ]"

# 6 no process-table searching
check "6 no pgrep or ps|grep" "! grep -nE 'pgrep|ps .*\\| *grep' '$ROOT/scripts/heavy-lock.sh' '$ROOT/scripts/gate.sh'"

# (the scratch folder is removed by the EXIT trap)
if [ $bad -eq 0 ]; then echo "test-heavy-lock: PASS"; else echo "test-heavy-lock: FAIL"; exit 1; fi
