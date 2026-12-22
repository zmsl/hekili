#!/usr/bin/env bash
# The UI kit's gallery page and dialogs as PNGs, for a person to look at (structure only). From the repo root:
#   tools/kit_png.sh <out dir outside the repo>
# Needs a Chromium browser: BROWSER=<path>, else Windows' Edge from WSL.
set -euo pipefail
OUT=${1:?usage: tools/kit_png.sh <out dir>}
mkdir -p "$OUT"
OUT=$(realpath "$OUT")
BROWSER=${BROWSER:-"/mnt/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"}
HTML=$(mktemp -d) # nothing is deleted: the pages stay there beside the run
KIT_PAGES="$HTML" LJ_JIT=off scripts/busted_lj.sh --exclude-tags=puc tests/Forever/ui_layout_png_spec.lua
win() { case $BROWSER in *.exe) wslpath -m "$1" ;; *) echo "$1" ;; esac }
for html in "$HTML"/*.html; do
    name=$(basename "$html" .html)
    base="$OUT/$name"
    size=${name##*_}
    "$BROWSER" --headless --disable-gpu --hide-scrollbars --screenshot="$(win "$base.png")" \
        --window-size="${size%x*},${size#*x}" "file:$(win "$html")" >/dev/null 2>&1
    test -s "$base.png"
    echo "$base.png"
done
