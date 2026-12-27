#!/bin/bash
# The automated part of the release checks in docs/manual-checks.md (AC1, D-0081; the plan is AC1 to AC6). It is not a
# gate step: it opens real windows, so it runs on its own, on a quiet, unlocked Mac.
#   usage: release-checks.sh --release <Staged.app> --debug <Staged.app> [--network] [--only <check>] [--out <folder>]
#   --release  a Release product (release-build.sh's); --debug  a Debug build (the gate's);
#   --only     one check: 1, 2, 5, 6, 7, 9, 12, 13, 14 or 15 (plan9-end, AC1's name, runs 1);
#   --network  check 12 uses the real list on GitHub (once per release); without it nothing goes online, and check 12
#              uses a local list made from HouseStyle's copy of the pack;
#   --out      the scratch folder (default: a new one under $TMPDIR); never the repo, never .ledger/.
# Checks so far (docs/manual-checks.md's numbers; AC1 and AC3, D-0081 and D-0082):
#   7  About: version, build, copyright, bundled folders, signature, no Debug hooks (static, on the Release product);
#   1  Plan 9's trailer stops at its end; the summary's row says "Shows the ending" and plays as "… · Summary";
#   2  Street Scene's trailer stops at its end; the player's window at a marked line (Abridged) against the still;
#   5  the Catalogue: House stock's counts against the bundled catalogue, a chosen drawing's ID, kind and size, "taxi";
#   6  add house-stock.stagedreel (under Added), refuse broken/escape.stagedreel (store unchanged), Remove asks first;
#   9  step through the words by Space and by a click, a stop at every hold, then straight through with the mode off;
#  14  the Home and Main Street drawings in their Catalogue groups, and the searches "house front" and "barn";
#  15  sink and swim test reels in the player's window at set times, the picture against StageRender's still;
#  12  Get More Reels downloads Ethan Frome into the scratch store: the row's size and lengths, Download to Installed,
#      the log line, the installed folder byte-identical to the pack it came from, its trailer opens on its content
#      warning and plays to its end (AC5);
#  13  the reel maker: a new reel, Robin added, a say "Good morning.", saved in scratch; the check says "No problems.",
#      StageRender --check says ok, the file has Robin and the say, and the player plays it with that balloon (AC5).
# The Debug checks run the copy's own Debug hooks and AC3's driver (`--release-check-drive`, in StagedApp.swift),
# which reads the windows' models and posts real key and mouse events. RELEASE_CHECKS_BREAK=<check> breaks one
# expected fact on purpose, to show that check can fail; never set it for a real run.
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
        -h|--help) sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "unknown argument $1" ;;
    esac
done
[ -n "$RELEASE" ] && [ -d "$RELEASE" ] || die "--release <Staged.app> is required"
[ -n "$DEBUG_APP" ] && [ -d "$DEBUG_APP" ] || die "--debug <Staged.app> is required"
case "$ONLY" in ""|1|2|5|6|7|9|12|13|14|15|plan9-end) ;; *) die "unknown check $ONLY (1, 2, 5, 6, 7, 9, 12, 13, 14, 15)" ;; esac
[ "$ONLY" = plan9-end ] && ONLY=1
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

# runs the Debug copy, isolated, for at most $1 seconds; then the log; the rest are the app's arguments. Give every
# "--flag value" pair first and the flags with no value last: AppKit pairs "-name value" arguments, so a lone flag in
# the middle takes the next flag as its value and leaves that one's value to be opened as a file, and then no window is
# made (AC1's first run; AC3's, twice).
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

# --- the Debug checks: one isolated copy, and ReleaseCheck to read what each run logged
DEBUG_CHECKS=(1 2 5 6 9 12 13 14 15)
need_debug=0
for c in "${DEBUG_CHECKS[@]}"; do want "$c" && need_debug=1; done
if [ "$need_debug" -eq 1 ]; then
    make_copy "$DEBUG_APP" debug; made=$?; DCOPY="$COPY"
    if [ "$made" -ne 0 ]; then
        echo "release-checks: cannot make an isolated Debug copy (see $OUT/logs/sign-debug.log); stopping" >&2; exit 2
    fi
    echo "release-checks: debug copy $DCOPY ($CHECK_ID), plist $HOME/Library/Preferences/$CHECK_ID.plist, store $OUT/store"
    RES="$DCOPY/Contents/Resources"
    CAT="$RES/catalogue"
    PLAN9="$RES/Packs/Plan 9 from Outer Space.stagedreel/reels" PLAN9_ITEM=pack:plan-9
    STREET="$RES/Packs/Street Scene.stagedreel/reels"
    RC="$ROOT/StageCore/.build/release/ReleaseCheck" SR="$ROOT/StageCore/.build/release/StageRender"
    if ! (cd "$ROOT/StageCore" && swift build -c release --product ReleaseCheck && swift build -c release --product StageRender) \
            >"$OUT/logs/build-releasecheck.log" 2>&1; then
        echo "release-checks: ReleaseCheck or StageRender did not build (logs/build-releasecheck.log); stopping" >&2; exit 2
    fi
fi
# RELEASE_CHECKS_BREAK=<check> breaks one expected fact on purpose, to show that check can fail (AC3's proofs)
BREAK="${RELEASE_CHECKS_BREAK:-}"
broken() { [ "$BREAK" = "$1" ]; }
# a check's result from a ReleaseCheck verdict: $1 id, $2 name, $3 the person's part, $4 the verdict, $5 its exit status
judge() { if [ "$5" -eq 0 ]; then record "$1" "$2" pass "$4" "$3"; else record "$1" "$2" fail "$4" "$3"; fi; }

# a reel played from 3 s before its end, with Play pressed: it must stop at its end. $1 tag, $2 reel. Prints the verdict.
plays_to_end() {
    local tag="$1" reel="$2" total at
    run_debug 60 "$OUT/logs/$tag-length.log" --reel "$reel" --reel-at 0 --end-probe
    total="$(sed -n 's/.* total=\([0-9.]*\)$/\1/p' "$OUT/logs/$tag-length.log" | tail -1)"
    [ -n "$total" ] || { echo "no total in the first probe (logs/$tag-length.log)"; return 1; }
    at="$(echo "$total - 3" | bc)"
    run_debug 60 "$OUT/logs/$tag-end.log" --reel "$reel" --reel-at "$at" --reel-play --end-probe \
        --window-shot "$OUT/stills/$tag-end.png"
    "$RC" probe "$OUT/logs/$tag-end.log"
}
# the player's window at a reel time, compared with StageRender's still there. $1 tag, $2 reel, $3 reel time.
# The tolerance: mean at most 2 of 255 a channel, at most 0.2% of pixels more than 32 apart on a channel. AC3's first
# good runs gave a worst mean of 0.08 and no pixel over 32 (the isolated copy opens at its default size, and the player
# draws its frame at the picture's own pixel width, so the two are nearly equal). The share is kept small because a small
# figure in a large scene (a swimmer at sea) changes few pixels: at 1% a still from the wrong moment passed. Never
# pixel-exact.
MAX_MEAN=2 MAX_OVER=0.2
window_matches() {
    local tag="$1" reel="$2" at="$3" still_at="$3"
    # broken on purpose: the still is drawn at the reel's first half second, not where the window was shot (2 s later
    # was not enough: a held balloon on a still street draws the same picture)
    if broken 15 || broken 2; then still_at=0.5; fi
    run_debug 60 "$OUT/logs/$tag.log" --reel "$reel" --reel-at "$at" --window-shot "$OUT/stills/$tag-window.png" --end-probe
    "$RC" compare "$reel" --catalogue "$CAT" "$still_at" "$OUT/stills/$tag-window.png" "$OUT/stills/$tag-still.png" \
        --max-mean "$MAX_MEAN" --max-over32 "$MAX_OVER"
}

# check 1: Plan 9's trailer reaches its end; the summary is marked "Shows the ending" and plays under its title
if want 1 || want plan9-end; then
    name="Plan 9's trailer and summary play"
    person="owner glance pending: does the trailer look right (stills/plan9-*.png); balloons inside the picture are AC2's test"
    v="$(plays_to_end plan9-trailer "$PLAN9/trailer.reel")"; s=$?
    problems=""
    [ "$s" -eq 0 ] || problems="trailer: $v"
    # the shelf's Plan 9: its length choice, then Summary played as Return plays it
    run_debug 60 "$OUT/logs/plan9-summary.log" --library-play "$PLAN9_ITEM" --release-check-drive library \
        --release-check-play summary --release-check-shot "$OUT/stills/plan9-summary.png"
    row="$(sed -n "s/.* check: length $PLAN9_ITEM summary note=//p" "$OUT/logs/plan9-summary.log" | head -1)"
    title="$(sed -n 's/.* check: played window title=\(.*\) shelf=.*/\1/p' "$OUT/logs/plan9-summary.log" | head -1)"
    want_title="Plan 9 from Outer Space · Summary"
    broken 1 && want_title="Plan 9 from Outer Space · Trailer"
    [ "$row" = "Shows the ending" ] || problems="$problems${problems:+; }the summary's row says \"${row:-nothing}\", not \"Shows the ending\""
    [ "$title" = "$want_title" ] || problems="$problems${problems:+; }the window's title is \"${title:-nothing}\", not \"$want_title\""
    grep -q ' check: FAIL' "$OUT/logs/plan9-summary.log" && problems="$problems${problems:+; }$(sed -n 's/.* check: FAIL //p' "$OUT/logs/plan9-summary.log" | head -1)"
    if [ -z "$problems" ]; then record 1 "$name" pass "$v; the summary's row says \"Shows the ending\"; the window reads \"$title\"" "$person"
    else record 1 "$name" fail "$problems" "$person"; fi
fi

# check 2: Street Scene's trailer reaches its end; a still at a marked line (Abridged) matches StageRender's
if want 2; then
    name="Street Scene's trailer and a marked line"
    person="owner glance pending: do the horns sit on the head and read as horns (stills/street-marked-window.png)"
    v="$(plays_to_end street-trailer "$STREET/trailer.reel")"; s=$?
    at="$("$RC" marked "$STREET/abridged.reel" --catalogue "$CAT" | head -1)"
    if [ -z "$at" ]; then record 2 "$name" fail "no marked line found in the Abridged length" "$person"
    else
        w="$(window_matches street-marked "$STREET/abridged.reel" "$at")"; ws=$?
        if [ "$s" -eq 0 ] && [ "$ws" -eq 0 ]; then record 2 "$name" pass "$v; marked line at $at s: $w" "$person"
        else record 2 "$name" fail "$([ "$s" -eq 0 ] || echo "trailer: $v; ")marked line at $at s: $w" "$person"; fi
    fi
fi

# checks 5 and 14: the Catalogue window, read from its model by the driver
if want 5 || want 14; then
    MANIFEST="$CAT/catalogue.json"
    if broken 5; then   # the catalogue's list one drawing short: the window's counts no longer equal it
        python3 -c 'import json,sys; c=json.load(open(sys.argv[1])); s=[p for p in c["productions"] if p["id"]=="stock"][0]; s["drawings"].pop(); json.dump(c,open(sys.argv[2],"w"))' \
            "$CAT/catalogue.json" "$OUT/logs/catalogue-broken.json"
        MANIFEST="$OUT/logs/catalogue-broken.json"
    fi
    run_debug 90 "$OUT/logs/catalogue.log" --catalogue-select stock/settings/old-taxi --release-check-drive catalogue \
        --release-check-search taxi --release-check-search "house front" --release-check-search barn \
        --release-check-shot "$OUT/stills/catalogue-old-taxi.png" --catalogue
    if want 5; then
        v="$("$RC" catalogue "$OUT/logs/catalogue.log" "$MANIFEST" --counts --select stock/settings/old-taxi --only-matching --search taxi)"
        judge 5 "The Catalogue window" "owner glance pending: one drawing's larger picture (stills/catalogue-old-taxi.png)" "$v" $?
    fi
    if want 14; then
        names="stock/cast/alex-the-parent,stock/cast/jo-the-parent,stock/cast/sam-the-older-child,stock/cast/pip-the-little-child"
        names="$names,stock/cast/ada-the-grandparent,stock/cast/len-the-grandparent,stock/cast/ray-the-shopkeeper"
        names="$names,stock/cast/meg-the-farmer,stock/cast/ned-the-cook,stock/animals/cat,stock/animals/horse,stock/animals/cow"
        names="$names,stock/animals/sheep,stock/animals/hen,stock/interiors/armchair,stock/interiors/bath"
        names="$names,stock/settings/grocer-s-shop,stock/settings/church,stock/settings/barn"
        broken 14 && names="$names,stock/cast/nobody-at-all"
        v="$("$RC" catalogue "$OUT/logs/catalogue.log" "$CAT/catalogue.json" --names "$names" --search "house front" --search barn)"
        judge 14 "Home and Main Street drawings in the Catalogue (window part)" "owner glance pending: a contact sheet of the new drawings, if wanted" "$v" $?
    fi
fi

# check 6: add and remove a reel file, in the scratch store
store_sum() { (cd "$OUT/store" && find . -print -type f -exec shasum -a 256 {} \; 2>/dev/null | LC_ALL=C sort | shasum -a 256 | cut -c1-16); }
if want 6; then
    name="Add and remove a reel file"
    person="the real File ▸ Add Reel… panel and the cover's Remove from Library… menu, once (the hooks skip both; the Remove button is clicked)"
    problems="" L="$OUT/logs/library"
    # 1. house-stock.stagedreel: installed, under Added, shown there
    run_debug 90 "$L-add.log" --library-add "$ROOT/Tests/packs/house-stock.stagedreel" --release-check-drive library \
        --release-check-shot "$OUT/stills/library-added.png"
    grep -q ' library: installed house-stock version' "$L-add.log" || problems="house-stock was not installed"
    grep -q ' check: shelf pack:house-stock kind=added ' "$L-add.log" || problems="$problems${problems:+; }house-stock is not on the shelf under Added"
    # the Added collection is every item of kind added (Library.matches); the shelf stays on the collection it shows,
    # which here (All Reels) holds it too
    grep -q ' check: collection [a-z]* shown=\(.*,\)\{0,1\}pack:house-stock\(,\|$\)' "$L-add.log" || problems="$problems${problems:+; }the shelf doesn't show house-stock"
    bundled_before="$(sed -n 's/.* check: shelf \([^ ]*\) kind=bundled .*/\1/p' "$L-add.log" | sort | tr '\n' ' ')"
    before="$(store_sum)"
    broken 6 && echo "planted by RELEASE_CHECKS_BREAK" >"$OUT/store/planted.txt"
    # 2. broken/escape.stagedreel: refused, says why, the store unchanged
    run_debug 90 "$L-refuse.log" --library-add "$ROOT/Tests/packs/broken/escape.stagedreel" --release-check-drive library
    grep -q ' library: refused escape.stagedreel: ' "$L-refuse.log" || problems="$problems${problems:+; }escape was not refused"
    note="$(sed -n 's/.* check: note title=//p' "$L-refuse.log" | head -1)"
    case "$note" in "Staged didn"*" body=Nothing was added."*) ;; *) problems="$problems${problems:+; }no note saying why (\"$note\")" ;; esac
    grep -q ' check: shelf pack:escape' "$L-refuse.log" && problems="$problems${problems:+; }escape is on the shelf"
    after="$(store_sum)"
    [ "$before" = "$after" ] || problems="$problems${problems:+; }the store changed when escape was refused"
    rm -f "$OUT/store/planted.txt"
    # 3. Remove: asks first (a sheet, nothing removed yet), then the cover is gone and the bundled reels stay
    run_debug 90 "$L-remove.log" --library-ask-remove pack:house-stock --release-check-drive library \
        --release-check-shot "$OUT/stills/library-removed.png" --release-check-confirm-remove
    sed -n '1,/ check: click Remove/p' "$L-remove.log" >"$L-remove-before.log"
    grep -q ' check: sheet text=Remove “' "$L-remove-before.log" || problems="$problems${problems:+; }Remove did not ask first"
    grep -q ' check: shelf pack:house-stock ' "$L-remove-before.log" || problems="$problems${problems:+; }house-stock was gone before Remove was clicked"
    grep -q ' library: remove house-stock' "$L-remove-before.log" && problems="$problems${problems:+; }it removed before asking"
    grep -q ' library: removed house-stock' "$L-remove.log" || problems="$problems${problems:+; }house-stock was not removed"
    grep -q ' check: after shelf pack:house-stock ' "$L-remove.log" && problems="$problems${problems:+; }house-stock is still on the shelf"
    [ -e "$OUT/store/Packs/house-stock" ] && problems="$problems${problems:+; }house-stock is still in the store"
    bundled_after="$(sed -n 's/.* check: after shelf \([^ ]*\) kind=bundled .*/\1/p' "$L-remove.log" | sort | tr '\n' ' ')"
    [ -n "$bundled_after" ] && [ "$bundled_after" = "$bundled_before" ] || problems="$problems${problems:+; }the reels that come with Staged changed: before \"$bundled_before\", after \"$bundled_after\""
    if [ -z "$problems" ]; then record 6 "$name" pass "house-stock added under Added; escape refused (\"${note%% body=*}\"), store unchanged; Remove asked, then removed it; these stayed: $bundled_after" "$person"
    else record 6 "$name" fail "$problems" "$person"; fi
fi

# check 9: step through the words, with Space and a click on the picture, then with the mode off
if want 9; then
    name="Step through the words with Space and a click"
    person="a real click on the picture, once (the driver posts a real Space but calls the click's handler: a made-up click never reaches an inactive window); and a real Space, once"
    expect="$PLAN9/trailer.reel"
    broken 9 && expect="$STREET/trailer.reel"   # the wrong reel's holds: the stop count no longer agrees
    # a flag with no value goes last (before --isolated): AppKit pairs "-name value" arguments, and a lone flag in the
    # middle left the next value to be opened as a file, so no window was made (found in AC3's first runs)
    run_debug 300 "$OUT/logs/step-on.log" --reel "$PLAN9/trailer.reel" --reel-at 0 --release-check-drive step-through \
        --release-check-shot "$OUT/stills/step-first-stop.png" --step-through
    von="$("$RC" step "$OUT/logs/step-on.log" "$expect" --catalogue "$CAT" --on)"; son=$?
    run_debug 120 "$OUT/logs/step-off.log" --reel "$PLAN9/trailer.reel" --reel-at 0 --release-check-drive step-through \
        --release-check-speed 2
    voff="$("$RC" step "$OUT/logs/step-off.log" "$PLAN9/trailer.reel" --catalogue "$CAT" --off)"; soff=$?
    if [ "$son" -eq 0 ] && [ "$soff" -eq 0 ]; then record 9 "$name" pass "on: $von; off (at 2x): $voff" "$person"
    else record 9 "$name" fail "on: $von; off: $voff" "$person"; fi
fi

# check 15: sink and swim in the player's window at set times, the picture against StageRender's still
if want 15; then
    name="Sink and swim in the player's window"
    person="owner glance pending: reads right, a ship going under and people in the water (stills/sw1-*-window.png)"
    problems="" passed=""
    for spec in "sw1-sink 1 9" "sw1-sink 2 4" "sw1-swim 1 5" "sw1-swim 2 6"; do
        set -- $spec
        reel="$ROOT/Tests/house/reels/$1.reel"
        at="$("$RC" reel-time "$reel" --catalogue "$CAT" "$2" "$3")" || { problems="$problems${problems:+; }$1 scene $2 has no moment $3 s"; continue; }
        v="$(window_matches "$1-s$2" "$reel" "$at")"
        if [ $? -eq 0 ]; then passed="$passed${passed:+; }$1 scene $2 at $3 s: ${v#compare: PASS: }"
        else problems="$problems${problems:+; }$1 scene $2 at $3 s: ${v#compare: FAIL: }"; fi
    done
    if [ -z "$problems" ]; then record 15 "$name" pass "$passed" "$person"; else record 15 "$name" fail "$problems" "$person"; fi
fi

# check 12: Get More Reels downloads Ethan Frome, into the scratch store
if want 12; then
    name="Get More Reels downloads Ethan Frome"
    person="nothing"
    problems="" G="$OUT/get-more" EF=ethan-frome
    mkdir -p "$G"
    # the pack the download is made from: HouseStyle's export beside the main checkout (as make-pack-list.py and
    # check-export.sh find it)
    common="$(git -C "$ROOT" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"
    SOURCE="$(dirname "${common:-$ROOT/.git}")/../HouseStyle/export/packs/Ethan Frome.stagedreel"
    app_version="$(plutil -extract CFBundleShortVersionString raw -o - "$DCOPY/Contents/Info.plist")"
    GCOPY="$DCOPY" list_args=() how=""
    if [ "$NETWORK" -eq 0 ]; then
        # routine: a local list and a local file, made here from that pack (needs: this app's own version)
        if [ ! -d "$SOURCE" ]; then problems="no HouseStyle export beside the checkout to make the local list from ($SOURCE)"
        elif ! python3 "$ROOT/scripts/make-pack-list.py" "Ethan Frome" --from "$(dirname "$SOURCE")" --out "$G/list" \
                --base-url "$(python3 -c 'import sys, urllib.parse as u; print("file://" + u.quote(sys.argv[1]))' "$G/list/")" --needs "$app_version" >"$OUT/logs/get-more-list.log" 2>&1; then
            problems="make-pack-list.py refused (logs/get-more-list.log)"
        fi
        LIST="$G/list/packs.json" list_args=(--pack-list "$G/list/packs.json")
        how="a local list made from HouseStyle's copy (no network)"
    else
        # --network: the real list on GitHub, as the app fetches it; the same file is read here, on its own
        LIST="$G/packs.json"
        if ! curl -sSfL --max-time 60 -o "$LIST" "https://github.com/Big-Shame-Software/Staged/releases/download/packs/packs.json"; then
            problems="the real list could not be fetched"
        else
            needs="$(python3 -c 'import json,sys; print(next(p.get("needs","0") for p in json.load(open(sys.argv[1]))["packs"] if p["id"]==sys.argv[2]))' "$LIST" "$EF" 2>/dev/null)"
            how="the real list on GitHub"
            # the list may ask for a Staged newer than this build (1.1.0 before R11's version lands): a second copy says
            # that version, as P5 did by hand; the report says so
            if [ -n "$needs" ] && [ "$(printf '%s\n%s\n' "$needs" "$app_version" | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)" != "$app_version" ]; then
                make_copy "$DEBUG_APP" debug-net-$needs && GCOPY="$COPY" && \
                    plutil -replace CFBundleShortVersionString -string "$needs" "$GCOPY/Contents/Info.plist" && \
                    codesign --force --deep --sign - "$GCOPY" >>"$OUT/logs/sign-debug-net.log" 2>&1 || problems="cannot make a copy that says $needs"
                how="$how, on a copy that says version $needs (this build says $app_version; the list needs $needs)"
            fi
        fi
    fi
    if [ -z "$problems" ]; then
        DSAVE="$DCOPY"; DCOPY="$GCOPY"
        run_debug 240 "$OUT/logs/get-more.log" ${list_args[@]+"${list_args[@]}"} --hide-bundled "$EF" --release-check-download "$EF" \
            --release-check-drive get-more --release-check-shot "$OUT/stills/get-more-installed.png" --get-more-reels
        DCOPY="$DSAVE"
        v="$("$RC" get-more "$OUT/logs/get-more.log" "$LIST" "$EF" --lengths 4)" || problems="$v"
        INSTALLED="$OUT/store/Packs/$EF"
        listed_version="$(python3 -c 'import json,sys; print(next(p["version"] for p in json.load(open(sys.argv[1]))["packs"] if p["id"]==sys.argv[2]))' "$LIST" "$EF" 2>/dev/null)"
        if [ ! -d "$INSTALLED" ]; then problems="$problems${problems:+; }nothing installed at Packs/$EF in the scratch store"
        else
            # broken on purpose: one installed file changed, so the folder is no longer the pack it came from
            broken 12 && printf ' ' >>"$INSTALLED/reels/summary.reel"
            if [ ! -d "$SOURCE" ]; then problems="$problems${problems:+; }no HouseStyle copy to compare the installed folder with"
            elif [ "$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$SOURCE/pack.json")" != "$listed_version" ]; then
                problems="$problems${problems:+; }HouseStyle's copy is not the version the list gives ($listed_version), so it can't be compared"
            elif ! diff -rq "$INSTALLED" "$SOURCE" >"$OUT/logs/get-more-diff.log" 2>&1; then
                problems="$problems${problems:+; }the installed folder differs from the pack it came from: $(head -2 "$OUT/logs/get-more-diff.log" | sed "s#$OUT/##g; s#$SOURCE#<source>#g" | tr '\n' ' ')"
            fi
            # its trailer: opens on its content warning (the opening card), and plays to its end
            trailer="$INSTALLED/$(python3 -c 'import json,sys; print(next(l["reel"] for l in json.load(open(sys.argv[1]))["lengths"] if l["length"]=="trailer"))' "$INSTALLED/pack.json")"
            span="$("$RC" find "$trailer" --catalogue "$CAT" "Content warning")"
            first="${span%% *}" last="${span##* }"
            if [ -z "$span" ] || [ "$(echo "$first > 0.2" | bc)" -eq 1 ]; then
                problems="$problems${problems:+; }the trailer does not open on its content warning (${span:-never up})"
            else
                w="$(window_matches ef-warning "$trailer" "$(echo "($first + $last) / 2" | bc -l | xargs printf '%.3f')")" \
                    || problems="$problems${problems:+; }the content warning in the player's window: $w"
            fi
            p="$(plays_to_end ef-trailer "$trailer")" || problems="$problems${problems:+; }trailer: $p"
        fi
    fi
    if [ -z "$problems" ]; then
        record 12 "$name" pass "$how; ${v#get-more: PASS: }; installed folder identical to the pack it came from (diff -rq); the trailer opens on its content warning (0 to $last s; ${w#compare: PASS: }); $p" "$person"
    else record 12 "$name" fail "${how:+$how: }$problems" "$person"; fi
fi

# check 13: the reel maker, a new reel with Robin and a say, saved in scratch, checked, and played
if want 13; then
    name="The reel maker: a new reel, a person, a line"
    person="the real drag from the Library onto the stage and the real Save panel, once each (the hooks make the same edit and save without them)"
    problems="" M="$OUT/maker" SAY="Good morning." ACTOR=robin
    mkdir -p "$M"
    SAVED="$M/good-morning.reel"
    said="$SAY"
    broken 13 && said="Good evening."   # broken on purpose: a say with other words
    # Robin dropped on the stage, a say on Robin's row at 1 s, saved there; the driver waits for the check to catch up
    run_debug 120 "$OUT/logs/maker.log" --maker-add stock/cast/robin-the-grown-up 0.45 0.8 \
        --maker-bar-add "$ACTOR" say 1 "$said" --maker-save-as "$SAVED" --release-check-drive maker \
        --release-check-shot "$OUT/stills/maker-saved.png" --maker-new
    summary="$(sed -n 's/.* check: maker saved=.* summary=\(.*\) problems=[0-9]* fallbacks=.*/\1/p' "$OUT/logs/maker.log" | head -1)"
    grep -q ' check: FAIL' "$OUT/logs/maker.log" && problems="the driver: $(sed -n 's/.* check: FAIL //p' "$OUT/logs/maker.log" | head -1)"
    [ "$summary" = "No problems." ] || problems="$problems${problems:+; }the check says \"${summary:-nothing}\", not \"No problems.\" $(sed -n 's/.* check: maker \(problem\|fallback\|note\) /\1: /p' "$OUT/logs/maker.log" | head -3 | tr '\n' ' ')"
    grep -q ' check: maker list noted=false' "$OUT/logs/maker.log" || problems="$problems${problems:+; }the maker's list noted the scratch file (it must not, in an isolated run)"
    if [ ! -f "$SAVED" ]; then problems="$problems${problems:+; }nothing saved at $SAVED"
    else
        # StageRender --check. A maker reel names no catalogue (the app finds house stock itself), and StageRender on the
        # command line sets none (BACKLOG rm1-render-catalogues), so it checks a copy that names the app's own bundled
        # catalogue, as RM1 to RM7 did; the file as saved is checked too, and its result kept in the log
        "$SR" --check "$SAVED" >"$OUT/logs/maker-check-as-saved.log" 2>&1
        python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); d["catalogue"]=sys.argv[2]; json.dump(d,open(sys.argv[3],"w"),indent=1)' \
            "$SAVED" "$CAT" "$M/good-morning-with-catalogue.reel"
        "$SR" --check "$M/good-morning-with-catalogue.reel" >"$OUT/logs/maker-check.log" 2>&1
        ok="$(grep '^ok:' "$OUT/logs/maker-check.log" | head -1)"
        [ -n "$ok" ] || problems="$problems${problems:+; }StageRender --check: $(grep -v '^$' "$OUT/logs/maker-check.log" | head -2 | tr '\n' ' ')"
        # the file itself has Robin and the say
        has="$(python3 - "$SAVED" "$ACTOR" "$SAY" <<'PY'
import json, sys
reel, actor, say = json.load(open(sys.argv[1])), sys.argv[2], sys.argv[3]
scenes = reel.get("scenes", [])
who = [s for s in scenes if (s.get("actors") or {}).get(actor, {}).get("use") == "stock/cast/robin-the-grown-up"]
says = [x for s in scenes for x in (s.get("actions") or []) if x.get("actor") == actor and x.get("verb") == "say" and x.get("text") == say]
print(("robin" if who else "no-robin") + " " + ("say" if says else "no-say"))
PY
)"
        [ "$has" = "robin say" ] || problems="$problems${problems:+; }the saved file: $has (wants Robin, as \"$ACTOR\", and a say \"$SAY\")"
        # reopened in the player: the balloon with those words, the window against the still there; then it plays
        span="$("$RC" find "$SAVED" --catalogue "$CAT" "$SAY")"
        if [ -z "$span" ]; then problems="$problems${problems:+; }the player never shows \"$SAY\""
        else
            at="$(echo "(${span%% *} + ${span##* }) / 2" | bc -l | xargs printf '%.3f')"
            w="$(window_matches maker-say "$SAVED" "$at")" || problems="$problems${problems:+; }the balloon in the player's window: $w"
        fi
        p="$(plays_to_end maker-reel "$SAVED")" || problems="$problems${problems:+; }played: $p"
    fi
    if [ -z "$problems" ]; then
        record 13 "$name" pass "the check says \"No problems.\"; StageRender --check (a copy naming the app's catalogue, rm1-render-catalogues): $ok; the file has Robin and the say \"$SAY\"; reopened, the balloon is up from ${span%% *} to ${span##* } s and the window at $at s matches the still (${w#compare: PASS: }); $p; the maker's own list did not note it" "$person"
    else record 13 "$name" fail "$problems" "$person"; fi
fi

if [ "$need_debug" -eq 1 ]; then
    # what the isolated runs left in their own domain, for the report (it should be nothing of the app's own)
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
# a pass with something left for a person is "mechanics pass": the machine proved the mechanics, not the look (research)
said() { if [ "$1" != pass ]; then echo "$1"; elif [ "$2" = nothing ]; then echo pass; else echo "mechanics pass"; fi; }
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
        echo "    {\"id\": $(json_str "$id"), \"name\": $(json_str "$name"), \"status\": \"$status\", \"result\": $(json_str "$(said "$status" "$person")"), \"evidence\": $(json_str "$evidence"), \"person\": $(json_str "$person")}$sep"
    done
    echo "  ],"
    echo "  \"needOwner\": [$(printf '"%s",' ${needs[@]+"${needs[@]}"} | sed 's/,$//')]"
    echo "}"
} >"$OUT/results.json"
{
    echo "# Staged release checks, $(date -u +%Y-%m-%d) UTC"
    echo
    echo "Machine checks only. Nothing here ticks a box in Help ▸ Manual Checks…; that stays the owner's."
    [ -z "$BREAK" ] || { echo; echo "**RELEASE_CHECKS_BREAK=$BREAK: check $BREAK was broken on purpose. This run proves nothing about the app.**"; }
    echo
    echo "| Check | | Result | Evidence | Still for a person |"
    echo "|---|---|---|---|---|"
    for r in ${RESULTS[@]+"${RESULTS[@]}"}; do IFS="$SEP" read -r id name status evidence person <<<"$r"; echo "| $id | $name | $(said "$status" "$person") | ${evidence//|/\\|} | $person |"; done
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
    echo "Not automated yet (AC2, AC4 to AC6): every check not in the table. Every still and log is kept in this folder."
} >"$OUT/report.md"

echo "release-checks: report $OUT/report.md"
[ "$ISOLATION" = pass ] || { echo "release-checks: FAIL: isolation broke; $passed of ${#RESULTS[@]} passed; still need the owner: ${needs[*]-}"; exit 1; }
echo "release-checks: $passed of ${#RESULTS[@]} passed (the machine's part; \"mechanics pass\" in the report where a person still looks)$([ "$failed" -gt 0 ] && echo ", $failed failed"); still need the owner: ${needs[*]-}"
[ "$failed" -eq 0 ]
