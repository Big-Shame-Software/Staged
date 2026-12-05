#!/bin/bash
# The gate every chunk passes (TRACKER rule 6), in order, stopping at the first failure:
#   1. StageCore's tests (swift test): 0 failures;
#   2. parity (scripts/check-parity.sh): every still of every bundled and test reel identical to 0.1.0;
#   3. the examples check (scripts/check-examples.sh);
#   4. the Debug app build, in Xcode's usual place for this project (never installed: Ledger installs builds).
# Ends with one line: "gate: PASS" or "gate: FAIL at <step>". Logs go to a temporary folder named in the output.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LOGS="$(mktemp -d)"
fail() { echo "gate: FAIL at $1 (logs in $LOGS)"; exit 1; }

echo "1/4 swift test"
(cd "$ROOT/StageCore" && swift test) > "$LOGS/test.log" 2>&1 || { tail -20 "$LOGS/test.log"; fail "swift test"; }
passed=$(grep -c "' passed (" "$LOGS/test.log"); failed=$(grep -c "' failed (" "$LOGS/test.log")
echo "    $passed passed, $failed failed"
[ "$failed" -eq 0 ] || fail "swift test"

echo "2/4 parity"
(cd "$ROOT/StageCore" && swift build -c release --product StageRender) > "$LOGS/render.log" 2>&1 || { tail -20 "$LOGS/render.log"; fail "StageRender build"; }
"$ROOT/scripts/check-parity.sh" 2>&1 | sed 's/^/    /'
[ "${PIPESTATUS[0]}" -eq 0 ] || fail "parity"

echo "3/4 examples"
"$ROOT/scripts/check-examples.sh" 2>&1 | sed 's/^/    /'
[ "${PIPESTATUS[0]}" -eq 0 ] || fail "examples"

echo "4/4 Debug app build"
(cd "$ROOT" && xcodebuild -project Staged.xcodeproj -scheme Staged -configuration Debug build) > "$LOGS/app.log" 2>&1 \
    || { grep -E "error:" "$LOGS/app.log" | head -20; fail "Debug app build"; }
grep -q "BUILD SUCCEEDED" "$LOGS/app.log" || fail "Debug app build"
echo "    BUILD SUCCEEDED"

echo "gate: PASS"
