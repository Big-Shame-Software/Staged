#!/bin/bash
# The export's own check (HT1, HT2): a pack's reel at one length exported as a web page, drawn by WebKit at 9 sample
# times a scene and compared with StageRender's stills within the accepted tolerance (scripts/export-stills.swift);
# and, when the Debug app is built, its export compared byte for byte with StageRender's.
#   usage: check-export.sh [--keep <folder>] [<pack> [<length>]]
#          check-export.sh [--keep <folder>] --all        (every bundled pack's trailer, one after another, then
#                                                          Ethan Frome's, the first download (P5), from HouseStyle's
#                                                          export beside the main checkout when it is there)
#   <pack> is a bundled pack's name ("Street Scene") or a path to a .stagedreel folder; the default is Plan 9 from
#   Outer Space. <length> is the reel's file name without .reel; the default is trailer.
#   --keep <folder> keeps the stills: <folder>/<pack> <length>/{ref,web}/<scene>@<k>.png, StageRender's and WebKit's.
#   Build StageRender first: cd StageCore && swift build -c release --product StageRender
# Ends with "check-export: PASS" or "check-export: FAIL ...". Other files go to a temporary folder, removed at the end.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RENDER="$ROOT/StageCore/.build/release/StageRender"
KEEP="" ALL=0 POS=()
while [ $# -gt 0 ]; do
    case "$1" in
        --keep) [ $# -ge 2 ] || { echo "check-export: --keep needs a folder" >&2; exit 2; }; KEEP="$2"; shift 2 ;;
        --all) ALL=1; shift ;;
        -h|--help) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        -*) echo "check-export: unknown option $1" >&2; exit 2 ;;
        *) POS+=("$1"); shift ;;
    esac
done
[ -x "$RENDER" ] || { echo "check-export: build StageRender first" >&2; exit 2; }
if [ -n "$KEEP" ]; then mkdir -p "$KEEP" || exit 2; KEEP="$(cd "$KEEP" && pwd)"; fi
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT

APP="$(cd "$ROOT" && xcodebuild -project Staged.xcodeproj -scheme Staged -configuration Debug -showBuildSettings 2>/dev/null | awk -F' = ' '/ BUILT_PRODUCTS_DIR /{print $2}')/Staged.app"

# one pack at one length; prints its lines and returns 0 on a pass
check_one() {
    local pack="$1" length="$2" name dir work
    case "$pack" in
        */*|*.stagedreel) ;;
        *) pack="$ROOT/Resources/Packs/$pack.stagedreel" ;;
    esac
    [ -f "$pack/reels/$length.reel" ] || { echo "check-export: FAIL: no $length.reel in $(basename "$pack")"; return 1; }
    name="$(basename "$pack" .stagedreel) $length"
    work="$OUT/$name"; mkdir -p "$work"
    dir="$work"; [ -n "$KEEP" ] && { dir="$KEEP/$name"; rm -rf "$dir/ref" "$dir/web"; mkdir -p "$dir"; }
    echo "== $name"
    "$RENDER" --export-html "$pack" --length "$length" -o "$work/page.html" | sed "s|$OUT/||" || { echo "check-export: FAIL at export ($name)"; return 1; }
    "$RENDER" "$pack/reels/$length.reel" "$dir/ref" --samples 9 >/dev/null || { echo "check-export: FAIL at reference stills ($name)"; return 1; }
    swift "$ROOT/scripts/export-stills.swift" "$work/page.html" "$dir/ref" "$dir/web" 0 9 | { if [ -n "$KEEP" ]; then cat; else tail -2; fi; }
    [ "${PIPESTATUS[0]}" -eq 0 ] || { echo "check-export: FAIL at WebKit stills ($name)"; return 1; }
    if [ -x "$APP/Contents/MacOS/Staged" ]; then
        "$APP/Contents/MacOS/Staged" --export-web "$pack" --export-length "$length" --export-to "$work/app.html" >/dev/null 2>&1 || { echo "check-export: FAIL at the app's export ($name)"; return 1; }
        cmp -s "$work/app.html" "$work/page.html" || { echo "check-export: FAIL: the app's export differs from StageRender's ($name)"; return 1; }
        echo "the app's export and StageRender's are byte-identical"
    else
        echo "note: no Debug app built; the app's export was not compared"
    fi
    [ -n "$KEEP" ] && echo "stills kept in $dir"
    return 0
}

failed=()
if [ "$ALL" = 1 ]; then
    [ ${#POS[@]} -eq 0 ] || { echo "check-export: --all takes no pack" >&2; exit 2; }
    for p in "$ROOT"/Resources/Packs/*.stagedreel; do
        check_one "$p" trailer || failed+=("$(basename "$p" .stagedreel)")
    done
    # the first download (P5): not bundled, so it is drawn from the copy the download file is made from
    common="$(git -C "$ROOT" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"
    download="$(dirname "${common:-$ROOT/.git}")/../HouseStyle/export/packs/Ethan Frome.stagedreel"
    if [ -d "$download" ]; then
        check_one "$download" trailer || failed+=("Ethan Frome (download)")
    else
        echo "== Ethan Frome (download): skipped, no HouseStyle export beside the checkout"
    fi
else
    check_one "${POS[0]:-Plan 9 from Outer Space}" "${POS[1]:-trailer}" || failed+=("${POS[0]:-Plan 9 from Outer Space}")
fi
if [ ${#failed[@]} -eq 0 ]; then echo "check-export: PASS"; else echo "check-export: FAIL (${failed[*]})"; exit 1; fi
