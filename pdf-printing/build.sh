#!/bin/bash
# Builds ghostscript-arm64.tar.xz, the converter that turns printed pages into
# PDF files. Needs a Mac with an Apple chip and Apple's Command Line Tools.
# Every part is downloaded from Homebrew's package server and checked against
# parts.txt. Nothing is installed on this Mac.
set -euo pipefail
cd "$(dirname "$0")"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/smm-gs.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
DL="$PWD/.downloads"   # kept, so that a second build is quick; checked every time
mkdir -p "$DL" "$WORK/ok" "$WORK/x" "$WORK/ghostscript/bin" "$WORK/ghostscript/lib" "$WORK/ghostscript/licences"
OUT="$WORK/ghostscript"

get_part() {   # name, SHA-256
  local file="$DL/$2.tar.gz"
  if ! echo "$2  $file" | shasum -a 256 -c - >/dev/null 2>&1; then
    curl -fsSL --retry 3 --max-time 120 -H "Authorization: Bearer QQ==" -o "$file" \
      "https://ghcr.io/v2/homebrew/core/$1/blobs/sha256:$2" || return 1
    echo "$2  $file" | shasum -a 256 -c - >/dev/null 2>&1 || { rm -f "$file"; return 1; }
  fi
  tar -xzf "$file" -C "$WORK/x" && touch "$WORK/ok/$1"
}
grep -v '^#' parts.txt >"$WORK/parts"
while IFS='|' read -r name _ sum _; do get_part "$name" "$sum" & done <"$WORK/parts"
wait
while IFS='|' read -r name _; do
  [ -f "$WORK/ok/$name" ] || { echo "Could not download or verify $name." >&2; exit 1; }
  mkdir -p "$OUT/licences/$name"
  find "$WORK/x/$name" -maxdepth 2 -type f \( -iname 'LICEN*' -o -iname 'COPYING*' -o -iname 'COPYRIGHT*' \) \
    -exec cp {} "$OUT/licences/$name/" \;
done <"$WORK/parts"
# Full licence texts that the packages only mention.
cp parts.txt licences/*.txt "$OUT/licences/"

# Copy the program and only the libraries it uses, and make them find each other
# inside this folder instead of in /opt/homebrew.
add() {   # source file, path inside the bundle
  local dst="$OUT/$2" ref base src
  local change=()
  [ ! -e "$dst" ] || return 0
  cp -L "$1" "$dst"; chmod 755 "$dst"
  while read -r ref; do
    case "$ref" in /usr/lib/*|/System/*) continue ;; esac
    base="$(basename "$ref")"
    change+=(-change "$ref" "@executable_path/../lib/$base")
    if [ "lib/$base" != "$2" ]; then
      src="$(find "$WORK/x" -path "*/lib/$base" | head -n 1)"
      [ -n "$src" ] || { echo "Missing library: $ref" >&2; exit 1; }
      add "$src" "lib/$base"
    fi
  done < <(otool -L "$1" | awk 'NR > 1 {print $1}')
  case "$2" in lib/*) change+=(-id "@executable_path/../$2") ;; esac
  install_name_tool "${change[@]}" "$dst" 2>/dev/null
  codesign -f -s - "$dst" 2>/dev/null
}
add "$(find "$WORK/x/ghostscript" -path '*/bin/gs')" bin/gs
cp -R "$WORK"/x/ghostscript/*/share/ghostscript "$OUT/share"

tar -cJf ghostscript-arm64.tar.xz -C "$WORK" ghostscript
echo "Built pdf-printing/ghostscript-arm64.tar.xz"
