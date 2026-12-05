#!/bin/bash
# Parity: every bundled reel and every test reel must draw the same pixels as when the manifest was captured.
# StageRender draws 9 stills per scene (--samples 9); the manifest holds one MD5 per still, plus the cast sheets.
#   usage: check-parity.sh capture [manifest]   writes the manifest (default Tests/parity/0.1.0.md5)
#          check-parity.sh [manifest]           compares with it; exits 1 on any difference
# Build StageRender first: (cd StageCore && swift build -c release --product StageRender)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RENDER="$ROOT/StageCore/.build/release/StageRender"
MODE=check
if [ "${1:-}" = "capture" ]; then MODE=capture; shift; fi
MANIFEST="${1:-$ROOT/Tests/parity/0.1.0.md5}"
[ -x "$RENDER" ] || { echo "check-parity: build StageRender first" >&2; exit 2; }
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
for reel in "$ROOT"/Resources/*.reel "$ROOT"/Tests/reels/*.reel; do
    name="$(basename "$reel" .reel)"
    "$RENDER" "$reel" "$OUT/$name" --samples 9 >/dev/null
done
"$RENDER" --cast-sheet "$OUT/cast-sheet" >/dev/null
LIST="$OUT/list.md5"
(cd "$OUT" && find . -name '*.png' | sort | while read -r f; do echo "$(md5 -q "$f")  ${f#./}"; done) > "$LIST"
if [ "$MODE" = capture ]; then
    cp "$LIST" "$MANIFEST"
    echo "check-parity: captured $(wc -l < "$MANIFEST" | tr -d ' ') stills in ${MANIFEST#$ROOT/}"
    exit 0
fi
if diff -q "$MANIFEST" "$LIST" >/dev/null; then
    echo "check-parity: $(wc -l < "$LIST" | tr -d ' ') of $(wc -l < "$MANIFEST" | tr -d ' ') stills identical"
    exit 0
fi
echo "check-parity: stills differ:" >&2
diff "$MANIFEST" "$LIST" | grep '^[<>]' | awk '{print $1, $3}' | sort -k2 | head -40 >&2
exit 1
