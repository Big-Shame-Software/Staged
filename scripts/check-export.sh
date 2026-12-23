#!/bin/bash
# The export's own check (HT1): Plan 9's trailer exported as a web page, drawn by WebKit at the 54 parity sample times
# (9 a scene) and compared with StageRender's stills within the accepted tolerance (scripts/export-stills.swift); and,
# when the Debug app is built, its export compared byte for byte with StageRender's.
#   usage: check-export.sh            (build StageRender first: cd StageCore && swift build -c release --product StageRender)
# Ends with "check-export: PASS" or "check-export: FAIL ...". Files go to a temporary folder, removed at the end.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RENDER="$ROOT/StageCore/.build/release/StageRender"
PACK="$ROOT/Resources/Packs/Plan 9 from Outer Space.stagedreel"
[ -x "$RENDER" ] || { echo "check-export: build StageRender first" >&2; exit 2; }
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
fail() { echo "check-export: FAIL at $1"; exit 1; }

"$RENDER" --export-html "$PACK" --length trailer -o "$OUT/trailer.html" | sed "s|$OUT/||" || fail "export"
"$RENDER" "$PACK/reels/trailer.reel" "$OUT/ref" --samples 9 >/dev/null || fail "reference stills"
swift "$ROOT/scripts/export-stills.swift" "$OUT/trailer.html" "$OUT/ref" "$OUT/web" 0 9 | tail -2 || fail "WebKit stills"

APP="$(cd "$ROOT" && xcodebuild -project Staged.xcodeproj -scheme Staged -configuration Debug -showBuildSettings 2>/dev/null | awk -F' = ' '/ BUILT_PRODUCTS_DIR /{print $2}')/Staged.app"
if [ -x "$APP/Contents/MacOS/Staged" ]; then
    "$APP/Contents/MacOS/Staged" --export-web "$PACK" --export-length trailer --export-to "$OUT/app.html" >/dev/null 2>&1 || fail "the app's export"
    cmp -s "$OUT/app.html" "$OUT/trailer.html" || fail "the app's export differs from StageRender's"
    echo "the app's export and StageRender's are byte-identical"
else
    echo "note: no Debug app built; the app's export was not compared"
fi
echo "check-export: PASS"
