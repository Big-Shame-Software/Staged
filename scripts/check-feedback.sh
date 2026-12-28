#!/bin/bash
# Help ▸ Report an Issue… (FB1): the issue link Staged's Help menu builds. It reads only and changes nothing.
#   1. the vendored BSSFeedback tests pass (swift test in Packages/Gadgets): IssueLink makes
#      https://github.com/Big-Shame-Software/Staged/issues/new with the app and macOS versions in the body, and nothing else;
#   2. StagedApp.swift calls FeedbackCommands(repository:) with origin's owner/name, and never the old FeedbackCommands(app:),
#      which wrote into a .statusque folder.
# Ends with "check-feedback: PASS" or "check-feedback: FAIL (n)", exit 0 or 1.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LOG="$(mktemp -d)/feedback-test.log"
FAILS=0
ok() { echo "    ok: $1"; }
bad() { echo "    FAIL: $1"; FAILS=$((FAILS + 1)); }

(cd "$ROOT/Packages/Gadgets" && swift test --filter BSSFeedbackTests) > "$LOG" 2>&1
code=$?
# Swift Testing's summary line: "Test run with 8 tests in 2 suites passed after …" (or "failed after …")
passed=$(grep -oE 'Test run with [0-9]+ tests? in [0-9]+ suites? passed' "$LOG" | grep -oE '[0-9]+' | head -1); passed=${passed:-0}
failed=$(grep -cE 'Test run with .* failed|Test .* failed after' "$LOG")
if [ "$code" -eq 0 ] && [ "$passed" -gt 0 ] && [ "$failed" -eq 0 ]; then ok "BSSFeedback tests: $passed passed"
else bad "BSSFeedback tests: exit $code, $passed passed, $failed failed (log: $LOG)"; fi

APP_SWIFT="$ROOT/Sources/StagedApp.swift"
origin=$(git -C "$ROOT" remote get-url origin 2>/dev/null | sed -E 's#^(https://github.com/|git@github.com:)##; s#\.git$##')
calls=$(grep -oE 'FeedbackCommands\(repository: "[^"]+"\)' "$APP_SWIFT" | sed -E 's/.*"([^"]+)".*/\1/')
if [ "$(printf '%s\n' "$calls" | grep -c .)" -eq 1 ] && [ "$calls" = "$origin" ]; then ok "FeedbackCommands(repository: \"$calls\") matches origin"
else bad "FeedbackCommands(repository:) is '${calls:-none}', origin is '${origin:-none}'"; fi
if grep -q 'FeedbackCommands(app:' "$APP_SWIFT"; then bad "the old FeedbackCommands(app:) is still called"
else ok "no FeedbackCommands(app:)"; fi

if [ "$FAILS" -eq 0 ]; then echo "check-feedback: PASS"; exit 0; else echo "check-feedback: FAIL ($FAILS)"; exit 1; fi
