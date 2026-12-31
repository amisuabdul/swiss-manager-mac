#!/bin/bash
# Collects the source code that must be offered together with a release, in
# dist/Swiss-Manager-Mac-Sources.tar. Nothing is uploaded.
# Run ./pdf-printing/build.sh first: it downloads and checks Ghostscript's source.
set -euo pipefail
cd "$(dirname "$0")/.."
WORK="$(mktemp -d "${TMPDIR:-/tmp}/smm-src.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
OUT="$WORK/Swiss-Manager-Mac-Sources"
DL="sources/.downloads"   # kept, so that a second run is quick; checked every time
mkdir -p "$DL" "$OUT/pdf-printing" "$OUT/wine-patch" dist
value() { sed -n "s/^$2=\"\(.*\)\"/\1/p" "$1"; }

GS_VER="$(value pdf-printing/build.sh VER)"; GS_SHA="$(value pdf-printing/build.sh SHA)"
GS="pdf-printing/.downloads/ghostscript-$GS_VER.tar.gz"
echo "$GS_SHA  $GS" | shasum -a 256 -c - || { echo "Run ./pdf-printing/build.sh first." >&2; exit 1; }
WINE="$(value wine-patch/build.sh WINE)"; WINE_SHA="$(value wine-patch/build.sh WINE_SHA)"
WINE_URL="$(sed -n 's/^WINE_URL="\(.*\)"/\1/p' wine-patch/build.sh | sed "s/\$WINE/$WINE/")"
if ! echo "$WINE_SHA  $DL/$WINE.tar.xz" | shasum -a 256 -c - >/dev/null 2>&1; then
  curl -fsSL --retry 3 --max-time 600 -o "$DL/$WINE.tar.xz" "$WINE_URL"
  echo "$WINE_SHA  $DL/$WINE.tar.xz" | shasum -a 256 -c -
fi
cp "$GS" pdf-printing/{README.md,build.sh,print-to-pdf} "$OUT/pdf-printing/"
cp "$DL/$WINE.tar.xz" wine-patch/{README.md,COPYING.LIB,build.sh,wow64cpu-rosetta2.patch} "$OUT/wine-patch/"
cp sources/README.md "$OUT/"
tar -cf dist/Swiss-Manager-Mac-Sources.tar -C "$WORK" Swiss-Manager-Mac-Sources
echo "Built dist/Swiss-Manager-Mac-Sources.tar"
