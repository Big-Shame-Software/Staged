#!/bin/bash
# The automated part of the release checks in docs/manual-checks.md (AC1, D-0081; the plan is AC1 to AC6). It is not a
# gate step: it opens real windows, so it runs on its own, on a quiet, unlocked Mac.
#   usage: release-checks.sh --release <Staged.app> --debug <Staged.app> [--network] [--only <id>] [--out <folder>]
#   --release  a Release product (release-build.sh's); --debug  a Debug build (the gate's);
#   --only     one check: 7 or plan9-end;  --network  allows the checks that go online (none yet, AC5);
#   --out      the scratch folder (default: a new one under $TMPDIR); never the repo, never .ledger/.
# Checks so far: 7 (About: version, build, copyright, bundled folders, signature, no Debug hooks; static) and
# plan9-end (the Debug copy opens Plan 9's trailer near its end, presses Play and stops at the end).
# Isolation: every app run is a copy in scratch with its own bundle id (CHECK_ID below), ad hoc re-signed. Debug runs
# always get --isolated and --store <scratch>. The owner's preferences file and Application Support/Staged are
# checksummed before and after; any change fails the run. The copy, its defaults and its saved state are removed at the end.
# It writes report.md and results.json in the scratch folder, keeps every log and still, and NEVER ticks a box: ticking
# stays the owner's, in Help ▸ Manual Checks… Last line: how many passed, and which still need the owner.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REAL_ID=io.github.big-shame-software.Staged
CHECK_ID=io.github.big-shame-software.Staged.check
PREFS="$HOME/Library/Preferences/$REAL_ID.plist"
STORE="$HOME/Library/Application Support/Staged"
RELEASE="" DEBUG_APP="" ONLY="" NETWORK=0 OUT=""

die() { echo "release-checks: $*" >&2; exit 2; }
while [ $# -gt 0 ]; do
    case "$1" in
        --release) [ $# -ge 2 ] || die "--release needs an app"; RELEASE="$2"; shift 2 ;;
        --debug) [ $# -ge 2 ] || die "--debug needs an app"; DEBUG_APP="$2"; shift 2 ;;
        --only) [ $# -ge 2 ] || die "--only needs a check id"; ONLY="$2"; shift 2 ;;
        --out) [ $# -ge 2 ] || die "--out needs a folder"; OUT="$2"; shift 2 ;;
        --network) NETWORK=1; shift ;;
        -h|--help) sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "unknown argument $1" ;;
    esac
done
[ -n "$RELEASE" ] && [ -d "$RELEASE" ] || die "--release <Staged.app> is required"
[ -n "$DEBUG_APP" ] && [ -d "$DEBUG_APP" ] || die "--debug <Staged.app> is required"
case "$ONLY" in ""|7|plan9-end) ;; *) die "unknown check $ONLY (7, plan9-end)" ;; esac
RELEASE="$(cd "$RELEASE" && pwd)" DEBUG_APP="$(cd "$DEBUG_APP" && pwd)"

# --- the scratch folder: new, outside the repo
[ -n "$OUT" ] || OUT="${TMPDIR:-/tmp}/staged-release-checks-$(date -u +%Y%m%dT%H%M%SZ)"
OUT="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$OUT")"   # checked before anything is made
case "$OUT/" in "$(cd "$ROOT" && pwd -P)/"*) die "the scratch folder must be outside the repository ($OUT)" ;; esac
mkdir -p "$OUT" || die "cannot make $OUT"
[ -z "$(ls -A "$OUT")" ] || die "the scratch folder is not empty: $OUT"
mkdir -p "$OUT/copies" "$OUT/store" "$OUT/logs" "$OUT/stills"

# --- refuse to start where isolation can't hold
pgrep -f "scripts/gate.sh" >/dev/null && die "a gate is running; the checks open windows, so run them when it is done"
# any running Staged (the owner's, another session's Debug app, another check copy) could change the owner's files
# during the run, or share the check domain: the before-and-after proof would then fail or mean nothing
pgrep -f "Staged.app/Contents/MacOS/Staged" >/dev/null && die "a Staged app is running; quit it first (the checks prove the owner's files don't change)"
LOCK="${TMPDIR:-/tmp}/$CHECK_ID.lock"
mkdir "$LOCK" 2>/dev/null || die "another release-checks run holds $LOCK (remove it if no run is going)"
trap 'rmdir "$LOCK" 2>/dev/null' EXIT
[ -n "$(defaults read "$CHECK_ID" 2>/dev/null)" ] && echo "release-checks: removing the check domain left from an earlier run"
defaults delete "$CHECK_ID" >/dev/null 2>&1
command -v codesign >/dev/null && command -v plutil >/dev/null || die "needs codesign and plutil"

# --- the owner's state: checksums of bytes, never timestamps
snapshot() {   # $1: file to write
    {
        echo "# preferences file"
        if [ -f "$PREFS" ]; then shasum -a 256 "$PREFS" | sed "s#  .*#  <prefs>#"; else echo "absent  <prefs>"; fi
        echo "# defaults domain, as cfprefsd serves it"
        defaults export "$REAL_ID" - 2>/dev/null | shasum -a 256 | sed "s#  -#  <domain>#"
        echo "# Application Support/Staged: every entry, and every file's bytes"
        if [ -d "$STORE" ]; then
            (cd "$STORE" && find . -print | LC_ALL=C sort | shasum -a 256 | sed "s#  -#  <entries>#")
            (cd "$STORE" && find . -type f -exec shasum -a 256 {} + | LC_ALL=C sort -k 2 | shasum -a 256 | sed "s#  -#  <files>#")
        else echo "absent  <store>"; fi
    } > "$1"
}
snapshot "$OUT/owner-before.txt"

# --- the check copy: own bundle id, ad hoc signed; refuses if it can't be made
COPIES=() COPY=""
make_copy() {   # $1: source app, $2: name; sets COPY to the copy's path
    local dst="$OUT/copies/$2/Staged.app"
    mkdir -p "$OUT/copies/$2"
    ditto "$1" "$dst" || return 1
    plutil -replace CFBundleIdentifier -string "$CHECK_ID" "$dst/Contents/Info.plist" || return 1
    codesign --force --deep --sign - "$dst" >"$OUT/logs/sign-$2.log" 2>&1 || return 1
    codesign --verify --deep --strict "$dst" >>"$OUT/logs/sign-$2.log" 2>&1 || return 1
    [ "$(plutil -extract CFBundleIdentifier raw -o - "$dst/Contents/Info.plist")" = "$CHECK_ID" ] || return 1
    COPIES+=("$dst")
    COPY="$dst"
}
cleanup() {
    pkill -f "$OUT/copies/" 2>/dev/null
    defaults delete "$CHECK_ID" >/dev/null 2>&1
    rm -f "$HOME/Library/Preferences/$CHECK_ID.plist"
    rm -rf "$HOME/Library/Saved Application State/$CHECK_ID.savedState" "$HOME/Library/Caches/$CHECK_ID" \
           "$HOME/Library/HTTPStorages/$CHECK_ID" "$HOME/Library/WebKit/$CHECK_ID"
    local lsr=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
    for c in ${COPIES[@]+"${COPIES[@]}"}; do [ -x "$lsr" ] && "$lsr" -u "$c" >/dev/null 2>&1; done
    rm -rf "$OUT/copies"
    rmdir "$LOCK" 2>/dev/null
}
trap cleanup EXIT

# runs the Debug copy, isolated, for at most $1 seconds; the rest are the app's arguments. Its log is the last one.
run_debug() {
    local limit="$1"; shift
    local log="$1"; shift
    # --isolated goes last: AppKit pairs "-name value" arguments, and "--isolated --store <x>" left <x> to be opened as a
    # file, so the player's picture never drew (AC1's first run)
    "$DCOPY/Contents/MacOS/Staged" -ApplePersistenceIgnoreState YES --store "$OUT/store" --log "$log" "$@" --isolated \
        >"$log.stdout" 2>&1 &
    local pid=$! k=0
    while kill -0 "$pid" 2>/dev/null; do
        sleep 1; k=$((k + 1))
        if [ "$k" -ge "$limit" ]; then kill "$pid" 2>/dev/null; echo "timed out after ${limit} s" >>"$log"; wait "$pid" 2>/dev/null; return 124; fi
    done
    wait "$pid"
}

# --- results
RESULTS=()   # id|name|status|evidence|person
SEP=$'\x1f'   # the field separator in RESULTS: never in evidence text
record() { RESULTS+=("$1$SEP$2$SEP$3$SEP$4$SEP$5"); echo "  $1 $3: $4"; }
want() { [ -z "$ONLY" ] || [ "$ONLY" = "$1" ]; }

echo "release-checks: scratch $OUT"
echo "release-checks: release $RELEASE"
echo "release-checks: debug   $DEBUG_APP"

# check 7: static, on the Release product itself (nothing is run)
if want 7; then
    "$ROOT/scripts/check-product.sh" "$RELEASE" >"$OUT/logs/check-7.log" 2>&1
    s=$?
    if [ "$s" -eq 0 ]; then record 7 "About says the version (static)" pass "$(grep -c '    ok:' "$OUT/logs/check-7.log") product checks ok" "nothing"
    else record 7 "About says the version (static)" fail "$(grep 'FAIL' "$OUT/logs/check-7.log" | head -3 | tr '\n' ' ')" "fix the build"; fi
fi

# plan9-end: the Debug copy, Plan 9's trailer, near its end, Play, stops at its end
if want plan9-end; then
    make_copy "$DEBUG_APP" debug; made=$?; DCOPY="$COPY"
    if [ "$made" -ne 0 ]; then
        echo "release-checks: cannot make an isolated Debug copy (see $OUT/logs/sign-debug.log); stopping" >&2; exit 2
    fi
    echo "release-checks: debug copy $DCOPY ($CHECK_ID), plist $HOME/Library/Preferences/$CHECK_ID.plist, store $OUT/store"
    REEL="$DCOPY/Contents/Resources/Packs/Plan 9 from Outer Space.stagedreel/reels/trailer.reel"
    RC="$ROOT/StageCore/.build/release/ReleaseCheck"
    (cd "$ROOT/StageCore" && swift build -c release --product ReleaseCheck) >"$OUT/logs/build-releasecheck.log" 2>&1 \
        || { record plan9-end "Plan 9's trailer plays to its end" fail "ReleaseCheck did not build" "fix the build"; RC=""; }
    if [ -n "$RC" ]; then
        # first run: the trailer's length at Standard, from the probe's own total=
        run_debug 60 "$OUT/logs/plan9-length.log" --reel "$REEL" --reel-at 0 --end-probe
        total="$(sed -n 's/.* total=\([0-9.]*\)$/\1/p' "$OUT/logs/plan9-length.log" | tail -1)"
        if [ -z "$total" ]; then
            record plan9-end "Plan 9's trailer plays to its end" fail "no total in the first probe (logs/plan9-length.log)" "look at the log"
        else
            at="$(echo "$total - 3" | bc)"
            run_debug 60 "$OUT/logs/plan9-end.log" --reel "$REEL" --reel-at "$at" --reel-play --end-probe \
                --window-shot "$OUT/stills/plan9-trailer-end.png"
            verdict="$("$RC" probe "$OUT/logs/plan9-end.log")"
            if [ $? -eq 0 ]; then record plan9-end "Plan 9's trailer plays to its end" pass "$verdict (still: stills/plan9-trailer-end.png)" "nothing"
            else record plan9-end "Plan 9's trailer plays to its end" fail "$verdict" "look at logs/plan9-end.log"; fi
        fi
    fi
    # what the isolated run left in its own domain, for the report (it should be nothing of the app's own)
    defaults export "$CHECK_ID" - 2>/dev/null | plutil -convert xml1 -o - - 2>/dev/null | sed -n 's#.*<key>\(.*\)</key>.*#\1#p' \
        | LC_ALL=C sort -u >"$OUT/check-domain-keys.txt"
fi

# --- the owner's state after: must be byte-identical
cleanup; trap - EXIT
snapshot "$OUT/owner-after.txt"
if diff -q "$OUT/owner-before.txt" "$OUT/owner-after.txt" >/dev/null; then ISOLATION=pass
else ISOLATION=fail; echo "release-checks: THE OWNER'S SETTINGS OR LIBRARY CHANGED; see owner-before.txt and owner-after.txt" >&2; fi

# --- the report
ALL_CHECKS=(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15)
passed=0 failed=0 ran=() needs=()
for r in ${RESULTS[@]+"${RESULTS[@]}"}; do
    IFS="$SEP" read -r id name status evidence person <<<"$r"
    ran+=("$id")
    if [ "$status" = pass ]; then passed=$((passed + 1)); else failed=$((failed + 1)); fi
    [ "$status" = pass ] && [ "$person" = nothing ] || needs+=("$id")
done
for c in ${ALL_CHECKS[@]+"${ALL_CHECKS[@]}"}; do [[ " ${ran[*]-} " == *" $c "* ]] || needs+=("$c"); done
json_str() { python3 -c 'import json,sys; print(json.dumps(sys.argv[1]))' "$1"; }
{
    echo "{"
    echo "  \"format\": \"staged-release-checks/1\","
    echo "  \"when\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\","
    echo "  \"release\": $(json_str "$(plutil -extract CFBundleShortVersionString raw -o - "$RELEASE/Contents/Info.plist" 2>/dev/null) ($(plutil -extract CFBundleVersion raw -o - "$RELEASE/Contents/Info.plist" 2>/dev/null))"),"
    echo "  \"isolation\": \"$ISOLATION\","
    echo "  \"network\": $([ "$NETWORK" -eq 1 ] && echo true || echo false),"
    echo "  \"checks\": ["
    n=0
    for r in ${RESULTS[@]+"${RESULTS[@]}"}; do
        IFS="$SEP" read -r id name status evidence person <<<"$r"
        n=$((n + 1)); sep=","; [ "$n" -eq "${#RESULTS[@]}" ] && sep=""
        echo "    {\"id\": $(json_str "$id"), \"name\": $(json_str "$name"), \"status\": \"$status\", \"evidence\": $(json_str "$evidence"), \"person\": $(json_str "$person")}$sep"
    done
    echo "  ],"
    echo "  \"needOwner\": [$(printf '"%s",' ${needs[@]+"${needs[@]}"} | sed 's/,$//')]"
    echo "}"
} >"$OUT/results.json"
{
    echo "# Staged release checks, $(date -u +%Y-%m-%d) UTC"
    echo
    echo "Machine checks only. Nothing here ticks a box in Help ▸ Manual Checks…; that stays the owner's."
    echo
    echo "| Check | | Result | Evidence | Still for a person |"
    echo "|---|---|---|---|---|"
    for r in ${RESULTS[@]+"${RESULTS[@]}"}; do IFS="$SEP" read -r id name status evidence person <<<"$r"; echo "| $id | $name | $status | ${evidence//|/\\|} | $person |"; done
    echo
    echo "**Isolation: $ISOLATION.** The owner's preferences file, its defaults domain and Application Support/Staged,"
    echo "before and after (SHA-256 of the bytes):"
    echo
    echo '```'; sed 's/^/before /' "$OUT/owner-before.txt"; sed 's/^/after  /' "$OUT/owner-after.txt"; echo '```'
    if [ -f "$OUT/check-domain-keys.txt" ]; then
        echo
        echo "Keys the isolated copy left in its own domain ($CHECK_ID) before it was removed: $(tr '\n' ' ' <"$OUT/check-domain-keys.txt")"
    fi
    echo
    echo "Not automated yet (AC2 to AC6): every check not in the table."
} >"$OUT/report.md"

echo "release-checks: report $OUT/report.md"
[ "$ISOLATION" = pass ] || { echo "release-checks: FAIL: isolation broke; $passed of ${#RESULTS[@]} passed; still need the owner: ${needs[*]-}"; exit 1; }
echo "release-checks: $passed of ${#RESULTS[@]} passed$([ "$failed" -gt 0 ] && echo ", $failed failed"); still need the owner: ${needs[*]-}"
[ "$failed" -eq 0 ]
