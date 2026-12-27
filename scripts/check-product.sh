#!/bin/bash
# Release check 7 and the no-Debug-hooks guard (AC1, D-0081), on a built Staged.app. release-build.sh runs it on every
# Release product; release-checks.sh runs it too. It reads the product only and changes nothing.
#   usage: check-product.sh <Staged.app> [--project <project.yml>]
#   1. CFBundleShortVersionString, CFBundleVersion and NSHumanReadableCopyright equal project.yml's, and the copyright
#      is the N©! line;
#   2. the bundled Packs/, catalogue/ and productions/ folders are in Contents/Resources and not empty;
#   3. the signature is valid (codesign --verify --deep --strict);
#   4. no Debug launch hook ships: none of HOOKS below is anywhere in the bundle. Each is longer than 15 bytes, because
#      Swift keeps a string of 15 bytes or fewer inside the code, where no search finds it.
# Ends with "check-product: PASS" or "check-product: FAIL (n)", exit 0 or 1; exit 2 on a usage error.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="" PROJECT="$ROOT/project.yml"
while [ $# -gt 0 ]; do
    case "$1" in
        --project) [ $# -ge 2 ] || { echo "check-product: --project needs a file" >&2; exit 2; }; PROJECT="$2"; shift 2 ;;
        -*) echo "check-product: unknown option $1" >&2; exit 2 ;;
        *) APP="$1"; shift ;;
    esac
done
[ -n "$APP" ] && [ -d "$APP" ] || { echo "usage: check-product.sh <Staged.app> [--project <project.yml>]" >&2; exit 2; }
[ -f "$PROJECT" ] || { echo "check-product: no $PROJECT" >&2; exit 2; }
PLIST="$APP/Contents/Info.plist"
HOOKS=(--export-video-to --export-video-panel --export-video-close-at --export-video-panel-read --get-more-download --library-ask-remove
       --catalogue-search --catalogue-select
       --release-check-drive --release-check-confirm-remove --release-check-search --release-check-shot
       --release-check-speed --release-check-play
       --release-check-download)   # the --release-check-* flags: the driver (AC3, D-0082; the last, AC5); --export-video-panel-read: AC4
FAILS=0
ok() { echo "    ok: $1"; }
bad() { echo "    FAIL: $1"; FAILS=$((FAILS + 1)); }

# the value of an Info.plist key in project.yml (a quoted string, as it is written there)
yml() { sed -n "s/^ *$1: \"\(.*\)\" *\$/\1/p" "$PROJECT" | head -1; }
key() { plutil -extract "$1" raw -o - "$PLIST" 2>/dev/null; }

echo "check-product: $APP"
for k in CFBundleShortVersionString CFBundleVersion NSHumanReadableCopyright; do
    want="$(yml "$k")" have="$(key "$k")"
    if [ -z "$want" ]; then bad "$k is not in $(basename "$PROJECT")"
    elif [ "$have" = "$want" ]; then ok "$k \"$have\""
    else bad "$k is \"$have\", project.yml says \"$want\""; fi
done
case "$(key NSHumanReadableCopyright)" in
    "N©! Big Shame Software "*) ok "the N©! copyright line" ;;
    *) bad "the copyright is not the N©! line" ;;
esac

for d in Packs catalogue productions; do
    dir="$APP/Contents/Resources/$d"
    if [ -d "$dir" ] && [ -n "$(ls -A "$dir" 2>/dev/null)" ]; then ok "Resources/$d ($(ls -A "$dir" | wc -l | tr -d ' ') entries)"
    else bad "Resources/$d is missing or empty"; fi
done

if out="$(codesign --verify --deep --strict "$APP" 2>&1)"; then ok "signature valid"
else bad "signature: $(echo "$out" | head -2 | tr '\n' ' ')"; fi

found=""
for h in "${HOOKS[@]}"; do
    hit="$(grep -rlaF -- "$h" "$APP" 2>/dev/null | head -1)"
    [ -n "$hit" ] && found="$found $h (${hit#"$APP"/})"
done
if [ -z "$found" ]; then ok "no Debug hook strings (${#HOOKS[@]} looked for)"
else bad "Debug hook strings in the product:$found"; fi

if [ "$FAILS" -eq 0 ]; then echo "check-product: PASS"; exit 0; fi
echo "check-product: FAIL ($FAILS)"; exit 1
