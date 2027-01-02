#!/bin/bash
# Compiles the two small Mac apps for Apple and Intel chips, into mac-app/build.
# Needs Apple's Command Line Tools (xcode-select --install).
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
WORK="$(mktemp -d "${TMPDIR:-/tmp}/smm-app.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
compile() {   # name, source files
  local name="$1" arch pids=() p; shift
  for arch in arm64 x86_64; do
    # "none": macOS 12 and later need no extra Swift compatibility libraries.
    swiftc -O -parse-as-library -target "$arch-apple-macos12" -runtime-compatibility-version none \
      -module-name SMM "$@" -o "$WORK/$name-$arch" &
    pids+=($!)
  done
  for p in "${pids[@]}"; do wait "$p"; done
  lipo -create "$WORK/$name-arm64" "$WORK/$name-x86_64" -output "$WORK/$name"
  mv -f "$WORK/$name" "build/$name"
}
compile Setup Shared.swift Setup.swift & A=$!
compile Starter Shared.swift KeepPlace.swift ArbiterTools.swift PhoneDoor.swift Worked.swift Starter.swift & B=$!
wait "$A"; wait "$B"
echo "Built mac-app/build/Setup and mac-app/build/Starter"
