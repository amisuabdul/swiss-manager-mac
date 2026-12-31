#!/bin/bash
# Rebuilds wow64cpu.dll from the official Wine source and wow64cpu-rosetta2.patch.
# Users never need this: the result is already in this folder. It is here so that
# anyone can check or change that file. Needs an Apple Silicon Mac and internet.
# Usage: wine-patch/build.sh [output file]     (default: replaces wow64cpu.dll)
set -euo pipefail
cd "$(dirname "$0")"
HERE="$PWD"
OUT="${1:-$HERE/wow64cpu.dll}"
case "$OUT" in /*) ;; *) OUT="$OLDPWD/$OUT" ;; esac

# Must match WINE_VER in install.sh.
WINE="wine-11.0"
WINE_URL="https://dl.winehq.org/wine/source/11.0/$WINE.tar.xz"
WINE_SHA="c07a6857933c1fc60dff5448d79f39c92481c1e9db5aa628db9d0358446e0701"
ZIG="zig-aarch64-macos-0.17.1"
ZIG_URL="https://ziglang.org/download/0.17.1/$ZIG.tar.xz"
ZIG_SHA="75f1bc7a1e9852f17ec9a0c1895f767c4ec56d46bc8a834920eece1d0359dd8d"

WORK="$(mktemp -d "${TMPDIR:-/tmp}/smm-patch.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
export ZIG_GLOBAL_CACHE_DIR="$WORK/cache" ZIG_LOCAL_CACHE_DIR="$WORK/cache"
cd "$WORK"

get() { curl -fsSL --retry 3 -o "$2" "$1" && echo "$3  $2" | shasum -a 256 -c -; }
get "$WINE_URL" wine.tar.xz "$WINE_SHA" & P1=$!
get "$ZIG_URL" zig.tar.xz "$ZIG_SHA" & P2=$!
wait "$P1"; wait "$P2"
tar -xJf wine.tar.xz "$WINE/include" "$WINE/dlls/wow64cpu"
tar -xJf zig.tar.xz
CC="$WORK/$ZIG/zig"

patch -p1 -s -d "$WINE" <"$HERE/wow64cpu-rosetta2.patch"

# Import and export lists for the functions cpu.c uses.
{ echo "LIBRARY ntdll.dll"; echo EXPORTS; printf '%s\n' \
    LdrDisableThreadCalloutsForDll LdrGetDllHandle NtProtectVirtualMemory \
    NtQuerySystemInformation RtlCaptureContext RtlFindExportedRoutineByName \
    RtlIsProcessorFeaturePresent RtlWow64GetThreadContext RtlWow64SetThreadContext \
    __wine_dbg_header __wine_dbg_output _vsnprintf memcpy; } >ntdll.def
printf 'LIBRARY wow64.dll\nEXPORTS\nWow64SystemServiceEx\n' >wow64.def
{ echo "LIBRARY wow64cpu.dll"; echo EXPORTS; printf '%s\n' \
    BTCpuGetBopCode BTCpuGetContext BTCpuIsProcessorFeaturePresent BTCpuProcessInit \
    BTCpuResetToConsistentState BTCpuSetContext BTCpuSimulate BTCpuTurboThunkControl \
    __wine_get_unix_opcode; } >exports.def
for lib in ntdll wow64; do "$CC" dlltool -m i386:x86-64 -k -d "$lib.def" -l "lib$lib.a"; done

"$CC" cc -target x86_64-windows-gnu -c "$WINE/dlls/wow64cpu/cpu.c" -o cpu.o -I "$WINE/include" \
  -D__WINE_PE_BUILD -D__WINESRC__ -Dvsnprintf=_vsnprintf -O2 -fPIC \
  -fno-sanitize=all -fno-stack-protector
"$CC" cc -target x86_64-windows-gnu -shared -nostdlib -Wl,--image-base,0x10000000 \
  -Wl,--entry,DllMain -Wl,--subsystem,console -Wl,-s \
  -o wow64cpu.dll cpu.o libntdll.a libwow64.a exports.def

# Wine only loads its own DLLs from its library folder when they carry this mark
# in the unused DOS header area, which Wine's own build tool also writes.
{ printf 'Wine builtin DLL'; head -c 16 /dev/zero; } | dd of=wow64cpu.dll bs=1 seek=64 conv=notrunc 2>/dev/null
# Clear the build time (4 bytes at 0x80), so every build gives the same file.
head -c 4 /dev/zero | dd of=wow64cpu.dll bs=1 seek=128 conv=notrunc 2>/dev/null
mv wow64cpu.dll "$OUT"
shasum -a 256 "$OUT"
