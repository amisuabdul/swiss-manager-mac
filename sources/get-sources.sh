#!/bin/bash
# Collects the source code that must be offered together with a release, in
# dist/Swiss-Manager-Mac-Sources.tar. Nothing is uploaded.
# Run ./pdf-printing/build.sh first: the build recipes come from its downloads.
set -euo pipefail
cd "$(dirname "$0")/.."
DL="$PWD/sources/.downloads"   # kept, so that a second run is quick; checked every time
WORK="$(mktemp -d "${TMPDIR:-/tmp}/smm-src.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
OUT="$WORK/Swiss-Manager-Mac-Sources"
mkdir -p "$DL" "$OUT/pdf-printing/recipes" "$OUT/pdf-printing/patches" "$OUT/wine-patch" "$WORK/ok" dist

get() {   # name, URL, SHA-256, target folder
  local file; file="$DL/$3-$(basename "$2")"
  if ! echo "$3  $file" | shasum -a 256 -c - >/dev/null 2>&1; then
    curl -fsSL --retry 3 --max-time 600 -o "$file" "$2" || return 1
    echo "$3  $file" | shasum -a 256 -c - >/dev/null 2>&1 || { rm -f "$file"; return 1; }
  fi
  cp "$file" "$4/$1-$(basename "$2")" && touch "$WORK/ok/$1"
}
need() { [ -f "$WORK/ok/$1" ] || { echo "Could not download or verify the source code of $1." >&2; exit 1; }; }

grep -v '^#' pdf-printing/parts.txt >"$WORK/parts"
WINE_URL="$(sed -n 's/^WINE_URL="\(.*\)"/\1/p' wine-patch/build.sh | sed "s/\$WINE/$(sed -n 's/^WINE="\(.*\)"/\1/p' wine-patch/build.sh)/")"
WINE_SHA="$(sed -n 's/^WINE_SHA="\(.*\)"/\1/p' wine-patch/build.sh)"
get wine "$WINE_URL" "$WINE_SHA" "$OUT/wine-patch" &
while IFS='|' read -r name _ _ _ url sum; do get "$name" "$url" "$sum" "$OUT/pdf-printing" & done <"$WORK/parts"
wait
need wine

# The recipe that Homebrew used for each part, and the patches named in it.
while IFS='|' read -r name _ package _; do
  need "$name"
  recipe="$OUT/pdf-printing/recipes/$name.rb"
  tar -xzOf "pdf-printing/.downloads/$package.tar.gz" "*/.brew/$name.rb" >"$recipe"
  [ -s "$recipe" ] || { echo "No build recipe for $name. Run ./pdf-printing/build.sh first." >&2; exit 1; }
  awk '/^ *patch do/ {p = 1} p && $1 == "url" {gsub(/"/, "", $2); u = $2}
       p && $1 == "sha256" {gsub(/"/, "", $2); print u, $2} p && /^ *end/ {p = 0}' "$recipe" |
    while read -r url sum; do
      get "$name-patch" "$url" "$sum" "$OUT/pdf-printing/patches" || { echo "Missing patch: $url" >&2; exit 1; }
    done
done <"$WORK/parts"
# Two things the recipes keep elsewhere: Ghostscript's fonts and a patch for libb2.
get ghostscript-fonts "https://downloads.sourceforge.net/project/gs-fonts/gs-fonts/8.11%20%28base%2035%2C%20GPL%29/ghostscript-fonts-std-8.11.tar.gz" \
  0eb6f356119f2e49b2563210852e17f57f9dcc5755f350a69a46a0d641a0c401 "$OUT/pdf-printing" || true
need ghostscript-fonts
get libb2-patch "https://raw.githubusercontent.com/Homebrew/homebrew-core/257557c878e2c2d4e5144c9c647e352cca09e74c/Patches/libtool/configure-big_sur.diff" \
  35acd6aebc19843f1a2b3a63e880baceb0f5278ab1ace661e57a502d9d78c93c "$OUT/pdf-printing/patches" || true
need libb2-patch
cp -R pdf-printing/licences "$OUT/pdf-printing/"
cp pdf-printing/{README.md,build.sh,parts.txt,print-to-pdf} "$OUT/pdf-printing/"
cp wine-patch/{README.md,COPYING.LIB,build.sh,wow64cpu-rosetta2.patch} "$OUT/wine-patch/"
cp sources/README.md "$OUT/"
tar -cf dist/Swiss-Manager-Mac-Sources.tar -C "$WORK" Swiss-Manager-Mac-Sources
echo "Built dist/Swiss-Manager-Mac-Sources.tar"
