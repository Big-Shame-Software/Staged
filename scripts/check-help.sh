#!/bin/bash
# Help must be current (HP1): running scripts/build-help.py must change nothing in Help/ or docs/MAKING-A-REEL.md.
# The guide's reference part is drawn from StageRender --reference, so a new reel key makes the pages stale until
# they are rebuilt. This runs the builder, compares with what was there, and puts the old files back if they differ,
# so the check never leaves the tree changed. Needs the release StageRender (the gate builds it first) and the
# Python `markdown` package. Prints each stale file and exits non-zero.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
[ -x StageCore/.build/release/StageRender ] || { echo "check-help: build StageRender first: cd StageCore && swift build -c release --product StageRender" >&2; exit 1; }
KEEP="$(mktemp -d)"
trap 'rm -rf "$KEEP"' EXIT
cp -R Help "$KEEP/Help"
cp docs/MAKING-A-REEL.md "$KEEP/MAKING-A-REEL.md"
python3 scripts/build-help.py > "$KEEP/build.log" 2>&1 || { tail -5 "$KEEP/build.log" >&2; echo "check-help: build-help.py failed" >&2; exit 1; }
status=0
stale="$(diff -rq "$KEEP/Help" Help; diff -q "$KEEP/MAKING-A-REEL.md" docs/MAKING-A-REEL.md)"
if [ -n "$stale" ]; then
    echo "$stale" | sed -E 's#^Files .* and (.*) differ$#check-help: stale: \1#; s#^Only in (.*): (.*)$#check-help: only in \1: \2#' | sed "s#$ROOT/##" >&2
    rm -rf Help && cp -R "$KEEP/Help" Help && cp "$KEEP/MAKING-A-REEL.md" docs/MAKING-A-REEL.md
    echo "check-help: Help is stale; run scripts/build-help.py and keep what it writes" >&2
    status=1
else
    echo "check-help: Help and docs/MAKING-A-REEL.md match what build-help.py writes"
fi
exit $status
