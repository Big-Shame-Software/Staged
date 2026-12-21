#!/bin/bash
# Every reel in Resources/ must be bundled: listed in project.yml, and (given the built app) present in its Resources.
# So must every reel pack in Resources/Packs/ (P3, D-0048): the folder is in project.yml, each pack passes
# bundle-packs.py --verify (its manifest, no licence), and the app holds an identical copy in Contents/Resources/Packs.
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
# the starter set (D-0048): every pack in Resources/Packs, checked, and in the app unchanged
if ls -d "$ROOT"/Resources/Packs/*.stagedreel > /dev/null 2>&1; then
    grep -q "path: Resources/Packs" "$ROOT/project.yml" \
        || { echo "check-bundled: Resources/Packs is not bundled in project.yml" >&2; status=1; }
    python3 "$ROOT/scripts/bundle-packs.py" --verify > /dev/null || { echo "check-bundled: a pack in Resources/Packs fails bundle-packs.py --verify" >&2; status=1; }
    for pack in "$ROOT"/Resources/Packs/*.stagedreel; do
        name="$(basename "$pack")"
        if [ -n "$APP" ] && ! diff -r "$pack" "$APP/Contents/Resources/Packs/$name" > /dev/null 2>&1; then
            echo "check-bundled: $name is missing from $APP/Contents/Resources/Packs, or differs" >&2; status=1
        fi
    done
fi
# the house style's folders (D-0037): listed in project.yml, and in the app with every house reel and the catalogue
for folder in catalogue productions; do
    if ! grep -q "path: Tests/house/$folder" "$ROOT/project.yml"; then
        echo "check-bundled: Tests/house/$folder is not bundled in project.yml" >&2; status=1
    fi
done
if [ -n "$APP" ]; then
    want=$(ls "$ROOT/Tests/house/productions/"*.reel | wc -l | tr -d ' ')
    n=$(ls "$APP/Contents/Resources/productions/"*.reel 2>/dev/null | wc -l | tr -d ' ')
    [ "$n" -eq "$want" ] || { echo "check-bundled: the app has $n house reels, not $want" >&2; status=1; }
    [ -f "$APP/Contents/Resources/catalogue/catalogue.json" ] || { echo "check-bundled: the app has no house catalogue" >&2; status=1; }
fi
[ "$status" -eq 0 ] && echo "check-bundled: every reel in Resources/ and every pack in Resources/Packs/ is bundled${APP:+ in the app}"
exit "$status"
