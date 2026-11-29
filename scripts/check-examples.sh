#!/bin/bash
# One source for the sample reels: Resources/ is the source; each copy in Examples/ must match its source byte for byte.
# Fails when a copy has no source or differs from it. Run by scripts/release-build.sh before the build.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
status=0
for copy in "$ROOT"/Examples/*.reel; do
    name="$(basename "$copy")"
    src="$ROOT/Resources/$name"
    if [ ! -f "$src" ]; then
        echo "check-examples: Examples/$name has no source in Resources/" >&2; status=1
    elif ! cmp -s "$src" "$copy"; then
        echo "check-examples: Examples/$name differs from Resources/$name" >&2; status=1
    fi
done
# The preset looks belong to the cabin reel and the cast-parity test reels only (scripts/check-presets.py).
if ! python3 -I "$ROOT/scripts/check-presets.py" "$ROOT"/Resources/*.reel "$ROOT"/Examples/*.reel "$ROOT"/Tests/reels/*.reel; then
    status=1
fi
"$(dirname "$0")/check-bundled.sh" || status=1
[ "$status" -eq 0 ] && echo "check-examples: every Examples copy matches its Resources source; no feature reel uses a preset look"
exit "$status"
