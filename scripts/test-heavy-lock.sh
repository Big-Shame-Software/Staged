#!/bin/bash
# Tests scripts/heavy-lock.sh in a scratch lock path (never the real lock). Prints one line per check and ends with
# "test-heavy-lock: PASS" or "FAIL". Takes about 75 seconds.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
H="$ROOT/scripts/heavy-lock.sh"
T="$(mktemp -d "${TMPDIR:-/tmp}/heavylock-test.XXXXXX")"
export STAGED_HEAVY_LOCK_PATH="$T/lock"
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

# 6 no process-table searching
check "6 no pgrep or ps|grep" "! grep -nE 'pgrep|ps .*\\| *grep' '$ROOT/scripts/heavy-lock.sh' '$ROOT/scripts/gate.sh'"

# (the scratch folder is removed by the EXIT trap)
if [ $bad -eq 0 ]; then echo "test-heavy-lock: PASS"; else echo "test-heavy-lock: FAIL"; exit 1; fi
