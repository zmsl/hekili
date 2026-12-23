#!/usr/bin/env bash
# The UI kit's gallery page and dialogs as PNGs, for a person to look at (structure only). From the repo root:
#   tools/kit_png.sh <out dir outside the repo> [a spec that writes pages into KIT_PAGES]
# ONLY=<pattern>: only the pictures whose name in the spec matches.
# Needs a Chromium browser: BROWSER=<path>, else Windows' Edge from WSL.
set -euo pipefail
OUT=$(realpath -m "${1:?usage: tools/kit_png.sh <out dir>}")
ROOT=$(git rev-parse --show-toplevel)
case "$OUT/" in "$ROOT"/*)
    echo "kit_png.sh: the out dir must be outside the repo: $OUT" >&2
    exit 1
    ;;
esac
mkdir -p "$OUT"
BROWSER=${BROWSER:-"/mnt/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"}
HTML=$(mktemp -d) # about 3 MB of pages: removed when every picture is made, kept when something fails
# the game's own letters, from the player's installed addons (never copied into the repo): the texts get their real widths
FONTS="/mnt/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/DialogueUI/Fonts"
if [ -f "$FONTS/frizqt__.ttf" ] && [ -f "$FONTS/ARIALN.ttf" ]; then
    cp "$FONTS/frizqt__.ttf" "$HTML/FRIZQT.ttf"
    cp "$FONTS/ARIALN.ttf" "$HTML/ARIALN.ttf"
    python3 tools/font_widths.py "$HTML/FRIZQT.ttf" "$HTML/ARIALN.ttf" >"$HTML/fonts.lua"
else
    echo "kit_png.sh: no game fonts in $FONTS: every letter is 7 px wide in these pictures" >&2
fi
KIT_PAGES="$HTML" LJ_JIT=off scripts/busted_lj.sh --exclude-tags=puc "${2:-tests/Forever/ui_layout_png_spec.lua}" ${ONLY:+--filter="$ONLY"}
win() { case $BROWSER in *.exe) wslpath -m "$1" ;; *) echo "$1" ;; esac }
for html in "$HTML"/*.html; do
    name=$(basename "$html" .html)
    base="$OUT/$name"
    size=${name##*_}
    # a picture left from an earlier run must not pass for this one
    if ! "$BROWSER" --headless --disable-gpu --hide-scrollbars --screenshot="$(win "$base.png")" \
        --window-size="${size%x*},${size#*x}" "file:$(win "$html")" >"$HTML/browser.log" 2>&1 ||
        ! [ -s "$base.png" ] || ! [ "$base.png" -nt "$html" ]; then
        cat "$HTML/browser.log" >&2
        echo "kit_png.sh: no new picture for $name (pages kept in $HTML)" >&2
        exit 1
    fi
    echo "$base.png"
done
rm -rf -- "$HTML"
