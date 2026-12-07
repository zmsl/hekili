#!/bin/sh
# tools/wowsims/onuse/run.sh <checkout>: the on-use item export (main.go) run in a wowsims/forever checkout at export.lua's
# pin (M.PIN), into this directory's onuse.tsv (the typed rows) and left_out.tsv (the on-use items it cannot type, with
# the reason). The checkout gets main.go as tools/hekilionuse/ for the run and loses it after. `make wowsims-onuse`.
set -e
here=$(cd "$(dirname "$0")" && pwd)
cd "$1"
pin=$(git rev-parse HEAD)
grep -q "PIN = \"$pin\"" "$here/../export.lua" || { echo "$1 is not at export.lua's pin" >&2; exit 1; }
trap 'rm -rf tools/hekilionuse' EXIT
mkdir -p tools/hekilionuse
cp "$here/main.go" tools/hekilionuse/main.go
[ -e sim/core/proto/api.pb.go ] || make sim/core/proto/api.pb.go
go run --tags=with_db ./tools/hekilionuse >"$here/onuse.tsv.new" 2>"$here/left_out.tsv.new"
mv "$here/onuse.tsv.new" "$here/onuse.tsv"
mv "$here/left_out.tsv.new" "$here/left_out.tsv"
