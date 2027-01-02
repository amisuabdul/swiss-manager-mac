#!/bin/bash
# Checks everything except Swiss-Manager itself, which is never downloaded here:
# that would load its author's server at every change. Uses a new, empty home
# folder, so it doesn't touch an installed copy. GitHub runs this on several Macs.
# Needs ./pdf-printing/build.sh and ./mac-app/build.sh, and a 32-bit test program:
#   tests/check.sh window32.exe
set -euo pipefail
PROGRAM="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
cd "$(dirname "$0")/.."
HOME="$(mktemp -d "${TMPDIR:-/tmp}/smm-test.XXXXXX")"
export HOME SMM_APPS_DIR="$HOME/Apps"
mkdir -p "$SMM_APPS_DIR" "$HOME/Documents" "$HOME/Downloads" "$HOME/Desktop"
SUPPORT="$HOME/Library/Application Support/SwissManagerMac"
LOG="$HOME/Library/Logs/SwissManagerMac.log"
export WINEPREFIX="$SUPPORT/prefix" WINEDEBUG=-all MVK_CONFIG_LOG_LEVEL=0
BIN="$SUPPORT/Wine Stable.app/Contents/Resources/wine/bin"
FAILED=0
finish() {
  "$BIN/wineserver" -k 2>/dev/null || true
  if [ "$FAILED" != 0 ]; then echo "--- log"; tail -60 "$LOG" 2>/dev/null || true; fi
  rm -rf "$HOME"
}
trap 'FAILED=1; echo "FAIL  line $LINENO"' ERR
trap finish EXIT

mkdir "$HOME/self"
./mac-app/build/Starter --self-test "$HOME/self"

mkdir "$HOME/pdf"
tar -xJf pdf-printing/ghostscript.tar.xz -C "$HOME/pdf"; cp pdf-printing/print-to-pdf "$HOME/pdf/"
print_page() {   # path of print-to-pdf
  rm -rf "$HOME/Swiss-Manager/Printed"
  printf '%%!PS-Adobe-3.0\n%%%%Title: (Pairings M\\374ller)\n%%%%EndComments\n/Helvetica findfont 20 scalefont setfont 72 700 moveto (Round 1) show showpage\n' |
    SMM_PRINT_NO_OPEN=1 "$1"
  for f in "$HOME/Swiss-Manager/Printed/Pairings Müller "*.pdf; do [ "$(head -c 4 "$f")" = "%PDF" ]; done
}
print_page "$HOME/pdf/print-to-pdf"
echo "pass  a page became a PDF"

# GitHub's Intel Macs run with System Integrity Protection off. Wine 11 cannot
# start there. Real Intel Macs have it on, so this says nothing about them.
if [ "$(uname -m)" = x86_64 ] && csrutil status | grep -q disabled; then
  echo "NOT TESTED  Wine, because System Integrity Protection is off on this Intel machine"
  echo "::warning::Wine was not tested on this Intel machine: System Integrity Protection is off"
  exit 0
fi

# Setup runs up to the point where it would install Swiss-Manager, and gets a
# file that isn't a program. It must refuse it and say so.
echo "not a program" >"$HOME/none.exe"
if OUT="$(./install.sh --ui --installer "$HOME/none.exe" </dev/null)"; then echo "FAIL  setup accepted a broken file"; FAILED=1; exit 1; fi
printf '%s\n' "$OUT" | grep -v '^bytes'
printf '%s\n' "$OUT" | grep -q '^error The Swiss-Manager file is damaged'
echo "pass  Wine and the Windows side were set up, and the broken file was refused"

"$BIN/wine" reg query 'HKLM\Software\Microsoft\Windows NT\CurrentVersion' /v CurrentBuild | grep -q 19045
echo "pass  Windows 10"
"$BIN/wineserver" -w; "$BIN/wineserver" -p60   # stay ready between the runs
for i in $(seq 1 20); do
  LINE="$("$BIN/wine" "$PROGRAM")" || { echo "FAIL  32-bit program, run $i"; FAILED=1; exit 1; }
done
echo "pass  32-bit program, 20 runs: ${LINE//$'\r'/}"

print_page "$SUPPORT/pdf-printing/print-to-pdf"
echo "pass  the installed converter works too"

# Names in other alphabets, as the app starts Wine: without a language setting.
mkdir "$HOME/Турнири"; echo ok >"$HOME/Турнири/Купа София.TUNx"
(cd "$HOME/Турнири" && env -u LANG -u LC_ALL -u LC_CTYPE "$BIN/wine" cmd /c copy "Купа София.TUNx" "Λευκός 上海.bak" >/dev/null)
cmp "$HOME/Турнири/Купа София.TUNx" "$HOME/Турнири/Λευκός 上海.bak"
echo "pass  Wine copies files with names in other alphabets"

./uninstall.sh --purge
[ ! -e "$SUPPORT" ] && [ -d "$HOME/Swiss-Manager/Printed" ]
echo "pass  removed, tournaments folder kept"
