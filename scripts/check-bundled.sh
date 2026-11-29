#!/bin/bash
# Every reel in Resources/ must be bundled: listed in project.yml, and (given the built app) present in its Resources.
# Prints each missing name and exits non-zero. Run by check-examples.sh (the list) and release-build.sh (the app).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="${1:-}"
status=0
for reel in "$ROOT"/Resources/*.reel; do
    name="$(basename "$reel")"
    if ! grep -q "Resources/$name" "$ROOT/project.yml"; then
        echo "check-bundled: $name is in Resources/ but not in project.yml, so it is not bundled" >&2; status=1
    fi
    if [ -n "$APP" ] && [ ! -f "$APP/Contents/Resources/$name" ]; then
        echo "check-bundled: $name is missing from $APP/Contents/Resources" >&2; status=1
    fi
done
[ "$status" -eq 0 ] && echo "check-bundled: every reel in Resources/ is bundled${APP:+ in the app}"
exit "$status"
