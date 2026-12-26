#!/bin/bash
# The only way to make a shippable Staged build (bss-release recipe).
#   - removes the old product first, so a failed build can never leave an old app behind;
#   - builds Release under /Users/Shared/bss-release (outside the home folder), with the prefix maps below, so no source
#     path or user name is left in the binary; coverage off; ad hoc signing (project.yml); no team;
#   - stops with the build's own exit status if the build fails (the log is printed);
#   - checks the product (check-product.sh: release check 7 and no Debug hooks, AC1), then
#   - ends with bss-check --app on the new product, and stops if the gate fails.
# Debug builds keep source paths and are never shipped. --clean also removes the derived folder first.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DERIVED=/Users/Shared/bss-release/derived
APP=/Users/Shared/bss-release/derived/Build/Products/Release/Staged.app
LOG=/Users/Shared/bss-release/release-build.log
GATE="$HOME/.claude/skills/bss-release/scripts/bss-check.sh"

mkdir -p /Users/Shared/bss-release
if [ "${1:-}" = "--clean" ]; then
    rm -rf /Users/Shared/bss-release/derived
fi
rm -rf /Users/Shared/bss-release/derived/Build/Products/Release/Staged.app

cd "$ROOT"
"$ROOT/scripts/check-examples.sh"   # the example copies must match their sources before any build
xcodegen generate >/dev/null

PREFIX="-debug-prefix-map $HOME=/src -debug-prefix-map $ROOT=/src -debug-prefix-map $(dirname "$ROOT")=/src"
CPREFIX="-fdebug-prefix-map=$HOME=/src -fdebug-prefix-map=$ROOT=/src -fdebug-prefix-map=$(dirname "$ROOT")=/src"

set +e
xcodebuild -project Staged.xcodeproj -scheme Staged -configuration Release \
    -derivedDataPath "$DERIVED" \
    CLANG_ENABLE_CODE_COVERAGE=NO DEBUG_INFORMATION_FORMAT=dwarf \
    OTHER_SWIFT_FLAGS="$PREFIX" OTHER_CFLAGS="$CPREFIX" \
    build > "$LOG" 2>&1
STATUS=$?
set -e
if [ "$STATUS" -ne 0 ]; then
    rm -rf /Users/Shared/bss-release/derived/Build/Products/Release/Staged.app   # a failed build leaves a partial bundle; never keep it
    grep -E "error:" "$LOG" | head -20 >&2 || true
    echo "release-build: xcodebuild failed (exit $STATUS); log at $LOG" >&2
    exit "$STATUS"
fi
grep -E "BUILD SUCCEEDED" "$LOG" >/dev/null || { echo "release-build: no BUILD SUCCEEDED in $LOG" >&2; exit 1; }

if [ ! -d "$APP" ]; then
    echo "release-build: the build reported success but there is no product at $APP" >&2
    exit 1
fi

"$ROOT/scripts/check-bundled.sh" "$APP"   # every reel in Resources/ must be in the app
"$ROOT/scripts/check-product.sh" "$APP"   # version, copyright, bundled folders, signature; no Debug hook ships (AC1)
echo "release-build: gate on $APP"
"$GATE" "$ROOT" --app "$APP"
