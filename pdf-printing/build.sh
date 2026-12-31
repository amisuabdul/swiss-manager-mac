#!/bin/bash
# Builds ghostscript.tar.xz, the converter that turns printed pages into PDF
# files, from Ghostscript's official source code. One program for Apple and Intel
# chips. Needs Apple's Command Line Tools. Takes a few minutes the first time.
set -euo pipefail
cd "$(dirname "$0")"
VER="10.08.1"
URL="https://github.com/ArtifexSoftware/ghostpdl-downloads/releases/download/gs10081/ghostscript-$VER.tar.gz"
SHA="a5e504299d3a605b86d7306d73f8be37a4531a492de2bccc22f4c3ff3b1c6594"
SRC="$PWD/.downloads/ghostscript-$VER.tar.gz"   # kept; get-sources.sh publishes it
WORK="$(mktemp -d "${TMPDIR:-/tmp}/smm-gs.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
mkdir -p .downloads "$WORK/ghostscript/bin"
if ! echo "$SHA  $SRC" | shasum -a 256 -c - >/dev/null 2>&1; then
  curl -fsSL --retry 3 --max-time 600 -o "$SRC" "$URL"
  echo "$SHA  $SRC" | shasum -a 256 -c -
fi
tar -xzf "$SRC" -C "$WORK"
cd "$WORK/ghostscript-$VER"
./configure CC="clang -arch arm64 -arch x86_64 -mmacosx-version-min=11.0" CPP="clang -E" \
  --without-x --disable-cups --disable-gtk --disable-fontconfig --disable-dbus \
  --without-tesseract --without-libidn --without-libpaper --with-drivers=pdfwrite >configure.log 2>&1 ||
  { tail -20 configure.log >&2; exit 1; }
make -j"$(sysctl -n hw.ncpu)" >make.log 2>&1 || { tail -20 make.log >&2; exit 1; }
strip -x bin/gs
codesign -f -s - bin/gs
# It must run on any Mac: both chips, and no libraries that macOS doesn't have.
for arch in arm64 x86_64; do lipo -archs bin/gs | grep -qw "$arch"; done
if otool -L bin/gs | grep -E '^[[:space:]]' | grep -vE '/usr/lib/|/System/'; then echo "Unexpected library" >&2; exit 1; fi
cp bin/gs "$WORK/ghostscript/bin/"
cp LICENSE "$WORK/ghostscript/"
cp doc/COPYING "$WORK/ghostscript/COPYING"
# The notices of the libraries that are built into it.
for lib in brotli extract freetype jbig2dec jpeg lcms2mt libpng openjpeg zlib; do
  find "$lib" -maxdepth 2 -type f \( -iname 'LICENSE*' -o -iname 'COPYING*' -o -iname 'README*' -o -iname 'FTL.TXT' \) |
    while read -r file; do mkdir -p "$WORK/ghostscript/licences/$lib"; cp "$file" "$WORK/ghostscript/licences/$lib/"; done
done
cd "$OLDPWD"
tar -cJf ghostscript.tar.xz -C "$WORK" ghostscript
echo "Built pdf-printing/ghostscript.tar.xz"
