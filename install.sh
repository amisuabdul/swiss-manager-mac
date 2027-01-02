#!/bin/bash
# Swiss-Manager for Mac: installs and updates everything. Unofficial.
# Made by Amisu Abdulsemiu Omotoyosi. Licence: AGPL-3.0-or-later, see NOTICE.md.
# Safe to run again: finished steps are skipped, tournament data is kept.
set -Eeuo pipefail   # -E: the ERR trap below also covers functions

SMM_VERSION="1.0.2"
SUPPORT="$HOME/Library/Application Support/SwissManagerMac"
PREFIX="$SUPPORT/prefix"
WINE_APP="$SUPPORT/Wine Stable.app"
WINE_STAMP="$SUPPORT/wine-version"
LOG="$HOME/Library/Logs/SwissManagerMac.log"

# When these change, setup replaces the Wine of people who already installed.
WINE_VER="11.0_1"
WINE_SHA256="b50dc50ec7f41d58b115a6b685d4d1315ba3c797bd3aa0f49213f2703cb82388"
# wine-patch/wow64cpu.dll and the Wine file it replaces. See wine-patch/README.md.
PATCH_SHA256="19640b7a8b96c9079dcc0297eb7c66bacd5ee049867463c13166e500c2ba65e2"
STOCK_SHA256="cbbf4d054d5488e19d82ea24e7c280c3408ee43b00fce708d1b559acada9d21e"
HERE="$(cd "$(dirname "$0")" && pwd)"
PATCH="$HERE/wine-patch/wow64cpu.dll"
PDF_SRC="$HERE/pdf-printing"
STARTER="$HERE/mac-app/build/Starter"
WINE_BASE="${SMM_WINE_BASE:-https://github.com/Gcenx/macOS_Wine_builds/releases/download/$WINE_VER}"   # SMM_...: only for testing
SM_PAGE="${SMM_SM_PAGE:-https://swiss-manager.at/download.aspx?lan=1}"
SM_DIRECT="${SMM_SM_DIRECT:-https://swiss-manager.at/unload/SwissManagerUniCodeSetup.exe}"
# Setup and Swiss-Manager versions known to work. The newest list is on GitHub.
VERSIONS_URL="https://raw.githubusercontent.com/amisuabdul/swiss-manager-mac/main/versions.txt"
ROSETTA_TERMS="https://www.apple.com/legal/sla/"
APP_ID="io.github.amisuabdul.swiss-manager-mac"
APPS="${SMM_APPS_DIR:-/Applications}"

GUI=0; INSTALLER=""; UPDATE=0; ALLOW_UNTESTED=0
while [ $# -gt 0 ]; do
  case "$1" in
    --ui) GUI=1 ;;
    --installer) INSTALLER="${2:?--installer needs a file path}"; shift ;;
    --update) UPDATE=1 ;;
    --allow-untested) ALLOW_UNTESTED=1 ;;
    -h|--help) cat <<'HELP'
Usage: ./install.sh [options]
  --installer FILE   use a SwissManagerUniCodeSetup.exe you downloaded yourself
  --update           download Swiss-Manager again and install it over the old one
  --allow-untested   do not ask when the Swiss-Manager version is not a tested one
  --ui               used by the Setup app: progress goes to standard output,
                     answers come from standard input
HELP
      exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done

[ "$(uname -s)" = "Darwin" ] || { echo "This installer only runs on macOS." >&2; exit 1; }
[ "$(id -u)" -ne 0 ] || { echo "Run as your normal user, not with sudo." >&2; exit 1; }
if [ -n "$INSTALLER" ]; then
  [ -f "$INSTALLER" ] || { echo "File not found: $INSTALLER" >&2; exit 1; }
  INSTALLER="$(cd "$(dirname "$INSTALLER")" && pwd)/$(basename "$INSTALLER")"
fi

mkdir -p "$SUPPORT" "$(dirname "$LOG")"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/smm.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

# --- Talking to the user -------------------------------------------------------
# tell LINE: a message for the Setup app, see mac-app/Setup.swift.
tell() { if [ "$GUI" = 1 ]; then printf '%s\n' "$1" || true; fi; }
say() { echo "==> $1" >>"$LOG"; if [ "$GUI" = 0 ]; then echo "==> $1"; fi; }
# ask NAME TERMINAL_QUESTION YES_WORD: succeeds only after a clear yes.
ask() {
  local reply=""
  if [ "$GUI" = 1 ]; then
    tell "ask $1"
    read -r reply || reply=""
    [ "$reply" = "yes" ]
  elif [ -t 0 ]; then
    echo "$2"
    read -r -p "$3? [y/N] " reply || reply=""
    case "$reply" in [Yy]*) return 0 ;; *) return 1 ;; esac
  else
    echo "$2"
    return 1
  fi
}
die() {
  echo "ERROR: $1" >>"$LOG"
  tell "error $1"
  [ "$GUI" = 1 ] || echo "Setup failed: $1 (Details are in Library/Logs/SwissManagerMac.log)"
  exit 1
}
stop() { echo "Stopped by the user." >>"$LOG"; [ "$GUI" = 1 ] || echo "Setup was stopped."; exit 0; }
# People send this log to others, so take the user's name out of it.
tidy_log() {
  local me; me="$(id -un)"
  [ -f "$LOG" ] || return 0
  LC_ALL=C sed -E -e "s|$HOME|~|g" -e "s#([Uu]sers[\\\\/]+)$me#\\1~#g" "$LOG" >"$TMP/log" && cat "$TMP/log" >"$LOG"
}

# --- One setup at a time, and tidying up ---------------------------------------
# The lock is a link whose target is our process id, so one left behind by a
# crash or power cut can be recognised and replaced.
LOCK="$SUPPORT/.setup.lock"
if ! ln -s "$$" "$LOCK" 2>/dev/null; then
  OLD_PID="$(readlink "$LOCK" || true)"
  if [ -n "$OLD_PID" ] && ps -p "$OLD_PID" -o command= 2>/dev/null | grep -q 'install\.sh'; then
    die "Setup is already running."
  fi
  rm -rf "$LOCK"
  ln -s "$$" "$LOCK" 2>/dev/null || die "Setup is already running."
fi
CURL_PID=""
BACKUP="$SUPPORT/.backup-prefix"       # copy of the Windows side, licence included
WINE_OLD="$SUPPORT/.old-wine"
BACKUP_READY=0; WINE_SWAPPED=0; FINISHED=0
put_back() {   # undo: the old Wine and the old Windows side return
  if [ "$WINE_SWAPPED" = 1 ] && [ -d "$WINE_OLD" ]; then
    rm -rf "$WINE_APP"; mv "$WINE_OLD" "$WINE_APP"; WINE_SWAPPED=0
    if [ -f "$WINE_STAMP.old" ]; then mv -f "$WINE_STAMP.old" "$WINE_STAMP"; else rm -f "$WINE_STAMP"; fi
  fi
  if [ "$BACKUP_READY" = 1 ] && [ -d "$BACKUP" ]; then
    rm -rf "$PREFIX"; mv "$BACKUP" "$PREFIX"; BACKUP_READY=0
    echo "The copy from before this setup was put back." >>"$LOG"
  fi
}
cleanup() {
  if [ -n "$CURL_PID" ]; then kill "$CURL_PID" 2>/dev/null || true; fi
  if [ "$FINISHED" = 0 ] && { [ "$BACKUP_READY" = 1 ] || [ "$WINE_SWAPPED" = 1 ]; }; then
    "$WINE_APP/Contents/Resources/wine/bin/wineserver" -k 2>/dev/null || true
    put_back || true
  fi
  tidy_log || true
  rm -rf "$TMP" "$LOCK" "$SUPPORT/.new-wine"
}
trap cleanup EXIT
trap stop TERM INT HUP
trap '' PIPE   # the Setup window may close first
trap 'die "A step stopped unexpectedly (line $LINENO)."' ERR
caffeinate -i -w $$ >/dev/null 2>&1 &   # keep the Mac awake meanwhile

echo "=== $(date '+%Y-%m-%d %H:%M:%S') Setup $SMM_VERSION, macOS $(sw_vers -productVersion), $(sysctl -n machdep.cpu.brand_string)" >>"$LOG"

# Changing Wine or the program while it is open could damage unsaved work.
while pgrep -u "$(id -u)" -f 'SwissManager\.exe' >/dev/null; do
  ask open "Swiss-Manager is open. Save your tournament and quit Swiss-Manager." "Carry on" || stop
done

sha256() { shasum -a 256 "$1" 2>/dev/null | awk '{print $1}' || true; }   # empty when there is no file

# Wine must fit on the disk before anything is downloaded.
need_space() {   # gigabytes
  while [ "$(df -Pk "$HOME" | awk 'NR == 2 {print $4}')" -lt $(($1 * 1000000)) ]; do
    ask space "Not enough free space. Setup needs about $1 GB. Free up some space first." "Carry on" || stop
  done
}

# fetch URL FILE [resume]: one download. The user can cancel meanwhile.
fetch() {
  local total=0 have rc=0 more=()
  if [ "${3:-}" = resume ]; then more=(-C -); else rm -f "$2"; fi
  tell "cancel 1"
  if [ "$GUI" = 1 ]; then
    total="$(curl -fsSIL --connect-timeout 15 --max-time 30 "$1" 2>/dev/null | tr -d '\r' | awk 'tolower($1) == "content-length:" {n = $2} END {print n + 0}' || true)"
  fi
  curl -fsSL --retry 3 --connect-timeout 15 --speed-limit 1000 --speed-time 45 ${more[@]+"${more[@]}"} -o "$2" "$1" >>"$LOG" 2>&1 &
  CURL_PID=$!
  while [ "$GUI" = 1 ] && kill -0 "$CURL_PID" 2>/dev/null; do
    have="$(stat -f %z "$2" 2>/dev/null || echo 0)"
    if [ "$total" -gt 0 ]; then tell "bytes $have $total"; fi
    sleep 0.5
  done
  wait "$CURL_PID" || rc=$?
  CURL_PID=""
  if [ "$rc" = 0 ] && [ "${total:-0}" -gt 0 ]; then tell "bytes $total $total"; fi
  tell "cancel 0"
  return "$rc"
}

# 1. Architecture and Rosetta 2. hw.optional.arm64 is correct even inside Rosetta.
APPLE_SILICON=0
if [ "$(sysctl -n hw.optional.arm64 2>/dev/null || echo 0)" = "1" ]; then
  APPLE_SILICON=1
  if ! arch -x86_64 /usr/bin/true 2>/dev/null; then
    ask rosetta "Swiss-Manager needs Rosetta 2, a free Apple component that is not on this Mac yet. Apple's software licence applies to it: $ROSETTA_TERMS" "Accept Apple's licence and install Rosetta 2" || stop
    tell "step rosetta"
    say "Installing Rosetta 2"
    softwareupdate --install-rosetta --agree-to-license >>"$LOG" 2>&1 || die "Rosetta could not be installed. Check your internet connection."
  else
    tell "here rosetta"
  fi
fi

# 2. Wine. Homebrew disabled its Wine casks on 2026-09-01, so fetch the same
#    Gcenx build directly and verify its checksum.
WINEBIN="$WINE_APP/Contents/Resources/wine/bin"
CPU_DLL="Contents/Resources/wine/lib/wine/x86_64-windows/wow64cpu.dll"
WANTED="$WINE_VER $PATCH_SHA256"
WINE_FILE="$SUPPORT/wine-$WINE_VER.tar.xz.part"   # kept when a download breaks off
tell "step wine"

# Without this fix Swiss-Manager closes seconds after opening on Apple chips,
# because Rosetta mishandles a 32-bit to 64-bit switch.
patch_wine() {   # path of a Wine app
  local target="$1/$CPU_DLL"
  [ "$APPLE_SILICON" = 1 ] || return 0
  if [ "$(sha256 "$target")" = "$PATCH_SHA256" ]; then return 0; fi
  [ "$(sha256 "$target")" = "$STOCK_SHA256" ] || return 1
  [ "$(sha256 "$PATCH")" = "$PATCH_SHA256" ] ||
    die "The file wine-patch/wow64cpu.dll is missing or damaged. Download Setup again."
  cp "$PATCH" "$target.new" && mv -f "$target.new" "$target"
}
wine_is_current() {
  [ -x "$WINEBIN/wine" ] || return 1
  if [ "$(cat "$WINE_STAMP" 2>/dev/null || true)" != "$WANTED" ]; then
    # Versions before 1.0.0 did not note the Wine version. They all used this one.
    [ ! -f "$WINE_STAMP" ] && [ "$WINE_VER" = "11.0_1" ] || return 1
  fi
  patch_wine "$WINE_APP" || return 1
  printf '%s\n' "$WANTED" >"$WINE_STAMP"
}
wine_is_complete() { [ "$(sha256 "$WINE_FILE")" = "$WINE_SHA256" ]; }
# For places with slow internet: a copy of Wine's file next to the downloaded
# disk image, or next to this script, saves the download.
find_local_wine() {
  local name="wine-stable-$WINE_VER-macos-x64.tar.xz" folder
  while read -r folder; do
    if [ -f "$folder/$name" ] && [ "$(sha256 "$folder/$name")" = "$WINE_SHA256" ]; then
      say "Using the Wine file next to Setup"
      cp "$folder/$name" "$WINE_FILE"
      return 0
    fi
  done < <(echo "$HERE"; hdiutil info 2>/dev/null | sed -n 's|^image-path *: *\(.*\)/[^/]*$|\1|p')
  return 1
}
if ! wine_is_current; then
  say "Downloading Wine"
  need_space 3
  if ! wine_is_complete && ! find_local_wine; then
    while :; do
      if fetch "$WINE_BASE/wine-stable-$WINE_VER-macos-x64.tar.xz" "$WINE_FILE" resume; then
        if wine_is_complete; then break; fi
        rm -f "$WINE_FILE"
        die "The Wine download was damaged. Try again."
      fi
      if wine_is_complete; then break; fi   # curl reports an error when nothing is left to load
      need_space 1
      ask offline "The download stopped. Check your internet connection." "Carry on" || stop
      tell "step wine"
    done
  fi
  say "Unpacking Wine"
  tell "percent 100"
  NEW_WINE="$SUPPORT/.new-wine"
  rm -rf "$NEW_WINE" "$WINE_OLD"; mkdir "$NEW_WINE"
  tar -xJf "$WINE_FILE" -C "$NEW_WINE"
  xattr -dr com.apple.quarantine "$NEW_WINE" 2>/dev/null || true
  patch_wine "$NEW_WINE/Wine Stable.app" || die "Wine is not the expected version. Download Setup again."
  if [ -d "$WINE_APP" ]; then
    WINEPREFIX="$PREFIX" "$WINEBIN/wineserver" -k 2>/dev/null || true
    if [ -f "$WINE_STAMP" ]; then cp "$WINE_STAMP" "$WINE_STAMP.old"; fi
    mv "$WINE_APP" "$WINE_OLD"
    WINE_SWAPPED=1
  fi
  mv "$NEW_WINE/Wine Stable.app" "$WINE_APP"
  printf '%s\n' "$WANTED" >"$WINE_STAMP"
  rm -rf "$NEW_WINE"
fi

export WINEPREFIX="$PREFIX" WINEDEBUG=-all MVK_CONFIG_LOG_LEVEL=0
# winemenubuilder would put Windows shortcuts on the Mac's Desktop.
export WINEDLLOVERRIDES="winemenubuilder.exe=d"
wine_() { "$WINEBIN/wine" "$@" >>"$LOG" 2>&1; }
# Wine saves its settings when it closes. Wait for that, but not for ever.
settle() {
  local n=0
  "$WINEBIN/wineserver" -w & local pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    n=$((n + 1)); if [ "$n" -gt 60 ]; then "$WINEBIN/wineserver" -k 2>/dev/null || true; fi
    sleep 0.5
  done
  wait "$pid" || true
}

# 3. Keep a copy of the Windows side before changing it. It holds the licence
#    activation. On a Mac disk the copy is instant and takes almost no space.
tell "step windows"
find_exe() {   # folder of a Windows side
  find "$1/drive_c" -type f -iname 'swissmanager*.exe' \
    ! -iname '*setup*' ! -iname '*help*' ! -iname 'unins*' 2>/dev/null | head -n 1
}
# A fingerprint of the activation. The code itself is never shown or logged.
licence() { grep -E '^"(CodeUC|CI)"=' "$1/user.reg" 2>/dev/null | sort | shasum -a 256 | awk '{print $1}'; }
if [ -d "$BACKUP" ]; then   # left by a crash or power cut
  if [ -n "$(find_exe "$PREFIX")" ] && [ "$(licence "$PREFIX")" = "$(licence "$BACKUP")" ]; then
    rm -rf "$BACKUP"
  else
    say "Putting back the copy from an interrupted setup"
    rm -rf "$PREFIX"; mv "$BACKUP" "$PREFIX"
  fi
fi
LICENCE_BEFORE=""
if [ -f "$PREFIX/user.reg" ]; then
  say "Keeping a copy of your licence and settings"
  settle
  rm -rf "$BACKUP.part"
  if ! cp -cR "$PREFIX" "$BACKUP.part" 2>/dev/null; then
    rm -rf "$BACKUP.part"
    need_space 2
    cp -Rp "$PREFIX" "$BACKUP.part" || die "There was no room for a safety copy. Nothing was changed."
  fi
  mv "$BACKUP.part" "$BACKUP"
  BACKUP_READY=1
  LICENCE_BEFORE="$(licence "$BACKUP")"
fi

# 4. Dedicated prefix in Windows 10 mode.
say "Preparing the Windows side"
tell "percent 20"
if ! wine_ wineboot -u; then
  # Seen on Intel Macs with this protection off; it is on unless somebody changed it.
  if [ "$APPLE_SILICON" = 0 ] && csrutil status 2>/dev/null | grep -q disabled; then
    die "Wine could not start. System Integrity Protection is switched off on this Mac, which can cause this. Apple explains how to switch it on again."
  fi
  die "The Windows side could not be created."
fi
tell "percent 50"
{
  printf 'REGEDIT4\n\n'
  # Cmd+C, Cmd+V, Cmd+S and Cmd+P work. Option stays free for typing accents.
  printf '[HKEY_CURRENT_USER\\Software\\Wine\\Mac Driver]\n"LeftCommandIsCtrl"="y"\n"RightCommandIsCtrl"="y"\n'
} >"$TMP/mac.reg"
wine_ regedit /S "Z:${TMP//\//\\}\\mac.reg"
wine_ winecfg -v win10
settle
tell "percent 65"

# 4b. A printer inside Wine. Swiss-Manager quits at startup when Windows has no
#     printer. Wine only offers the printers set up on the Mac, so a Mac without
#     one needs this built-in entry. Nothing is changed in the Mac's own printer
#     settings. Wine prints PostScript, which macOS can no longer open, so each
#     page is passed to pdf-printing/print-to-pdf, which makes a PDF of it.
#     Where that converter cannot run, pages go to a PostScript file as before.
PRINTER="Print to file"
PORT="FILE:"
PDF_DIR="$SUPPORT/pdf-printing"
install_pdf() {
  local new="$TMP/pdf-printing"
  mkdir -p "$new" || return 1
  tar -xJf "$PDF_SRC/ghostscript.tar.xz" -C "$new" 2>>"$LOG" || return 1
  cp "$PDF_SRC/print-to-pdf" "$new/" && chmod 755 "$new/print-to-pdf" || return 1
  xattr -dr com.apple.quarantine "$new" 2>/dev/null || true
  "$new/ghostscript/bin/gs" --version >>"$LOG" 2>&1 || return 1
  rm -rf "$PDF_DIR" && mv "$new" "$PDF_DIR"
}
if install_pdf; then
  # Wine runs this with /bin/sh, which fills in $HOME.
  PORT='|"$HOME/Library/Application Support/SwissManagerMac/pdf-printing/print-to-pdf"'
else
  say "Printing to PDF is not available on this Mac"
  PDF_NOTE="Printing to PDF is not available on this Mac. Use Excel export instead."
fi
add_printer() {
  local spool="$PREFIX/drive_c/windows/system32/spool" lib="$WINEBIN/../lib/wine" src arch
  for arch in x64 w32x86; do
    # Swiss-Manager is a 32-bit program, so both versions of the driver are needed.
    src="$lib/x86_64-windows/wineps.drv"
    if [ "$arch" = w32x86 ]; then src="$lib/i386-windows/wineps.drv"; fi
    mkdir -p "$spool/drivers/$arch/3" "$spool/prtprocs/$arch" || return 1
    cp -f "$src" "$spool/drivers/$arch/3/wineps.drv" || return 1
    cp -f "$src" "$spool/prtprocs/$arch/wineps.drv" || return 1
    cat >"$spool/drivers/$arch/3/smmfile.ppd" <<'PPD' || return 1
*PPD-Adobe: "4.3"
*FormatVersion: "4.3"
*FileVersion: "1.0"
*LanguageVersion: English
*LanguageEncoding: ISOLatin1
*PCFileName: "SMMFILE.PPD"
*Manufacturer: "Generic"
*Product: "(Print to file)"
*PSVersion: "(3010.000) 0"
*ModelName: "Print to file"
*ShortNickName: "Print to file"
*NickName: "Print to file"
*LanguageLevel: "3"
*ColorDevice: True
*DefaultColorSpace: RGB
*FileSystem: False
*TTRasterizer: Type42
*DefaultResolution: 600dpi
*OpenUI *PageSize: PickOne
*DefaultPageSize: A4
*PageSize A4/A4: "<</PageSize[595 842]>>setpagedevice"
*PageSize Letter/US Letter: "<</PageSize[612 792]>>setpagedevice"
*PageSize A3/A3: "<</PageSize[842 1191]>>setpagedevice"
*CloseUI: *PageSize
*OpenUI *PageRegion: PickOne
*DefaultPageRegion: A4
*PageRegion A4/A4: "<</PageSize[595 842]>>setpagedevice"
*PageRegion Letter/US Letter: "<</PageSize[612 792]>>setpagedevice"
*PageRegion A3/A3: "<</PageSize[842 1191]>>setpagedevice"
*CloseUI: *PageRegion
*DefaultImageableArea: A4
*ImageableArea A4/A4: "18 18 577 824"
*ImageableArea Letter/US Letter: "18 18 594 774"
*ImageableArea A3/A3: "18 18 824 1173"
*DefaultPaperDimension: A4
*PaperDimension A4/A4: "595 842"
*PaperDimension Letter/US Letter: "612 792"
*PaperDimension A3/A3: "842 1191"
*DefaultFont: Courier
*Font Courier: Standard "(002.004S)" Standard ROM
*Font Helvetica: Standard "(001.006S)" Standard ROM
*Font Times-Roman: Standard "(001.007S)" Standard ROM
PPD
  done

  local print='HKEY_LOCAL_MACHINE\System\CurrentControlSet\Control\Print'
  local user='HKEY_CURRENT_USER\Software\Microsoft\Windows NT\CurrentVersion' env
  local port="${PORT//\"/\\\"}" default   # quotes are escaped in a .reg file
  {
    printf 'REGEDIT4\n\n'
    for env in "Windows x64" "Windows NT x86"; do
      printf '[%s\\Environments\\%s\\Print Processors\\wineps]\n"Driver"="wineps.drv"\n\n' "$print" "$env"
      printf '[%s\\Environments\\%s\\Drivers\\Version-3\\%s]\n' "$print" "$env" "$PRINTER"
      printf '"Version"=dword:00000003\n"Driver"="wineps.drv"\n"Configuration File"="wineps.drv"\n'
      printf '"Data File"="smmfile.ppd"\n"Datatype"="RAW"\n"Print Processor"="wineps"\n"Help File"=""\n"Monitor"=""\n\n'
    done
    printf '[%s\\Printers\\%s]\n' "$print" "$PRINTER"
    printf '"Name"="%s"\n"Printer Driver"="%s"\n"Port"="%s"\n' "$PRINTER" "$PRINTER" "$port"
    printf '"Print Processor"="wineps"\n"Datatype"="RAW"\n"Attributes"=dword:00000040\n'
    printf '"Description"=""\n"Location"=""\n"Parameters"=""\n"Separator File"=""\n"Share Name"=""\n'
    printf '"Priority"=dword:00000001\n"Default Priority"=dword:00000001\n"Status"=dword:00000000\n'
    printf '"StartTime"=dword:00000000\n"UntilTime"=dword:00000000\n\n'
    printf '[%s\\Devices]\n"%s"="wineps.drv,%s"\n\n' "$user" "$PRINTER" "$port"
    printf '[%s\\PrinterPorts]\n"%s"="wineps.drv,%s,15,45"\n\n' "$user" "$PRINTER" "$port"
    # Leave an existing default, such as a real Mac printer, alone.
    default="$("$WINEBIN/wine" reg query "$user\\Windows" /v Device 2>/dev/null | grep REG_SZ || true)"
    if ! grep -qE 'REG_SZ +[^ ]' <<<"$default" || grep -qF "$PRINTER," <<<"$default"; then
      printf '[%s\\Windows]\n"Device"="%s,wineps.drv,%s"\n' "$user" "$PRINTER" "$port"
    fi
  } >"$TMP/printer.reg"
  wine_ regedit /S "Z:${TMP//\//\\}\\printer.reg" || return 1
  "$WINEBIN/wineserver" -w
  # Read it back through the 32-bit side, which is what Swiss-Manager uses.
  "$WINEBIN/wine" 'C:\windows\syswow64\reg.exe' query "$print\\Printers\\$PRINTER" /v Port 2>>"$LOG" | grep -qF "$PORT"
}
add_printer || die "The built-in printer could not be set up. Swiss-Manager cannot start without a printer."
tell "percent 85"

# 5. Tournaments go to ~/Swiss-Manager, which is what "Documents" opens inside
#    Swiss-Manager. The Mac's own Documents folder is often synced to iCloud,
#    which can disturb open files. Older versions of this setup used it, so files
#    from there are copied. The originals are never changed or deleted.
DATA="$HOME/Swiss-Manager"
use_data_folder() {
  local docs old part
  docs="$PREFIX/drive_c/users/$(id -un)/Documents"
  mkdir -p "$DATA" || return 1
  if [ "$(readlink "$docs" || true)" = "$DATA" ]; then return 0; fi
  old="$docs/SwissManagerUniCode"
  if [ -d "$old" ] && [ ! -e "$DATA/SwissManagerUniCode" ]; then
    say "Copying your tournaments to the Swiss-Manager folder"
    part="$DATA/.copying"
    rm -rf "$part"
    if ! { cp -Rp "$old" "$part" && diff -rq "$old" "$part"; } >>"$LOG" 2>&1; then
      rm -rf "$part"
      return 1
    fi
    mv "$part" "$DATA/SwissManagerUniCode" || return 1
  fi
  if [ -L "$docs" ]; then
    rm "$docs" || return 1
  elif [ -d "$docs" ]; then
    # A real folder: keep it next to the new link.
    mv "$docs" "$docs before $(date '+%Y-%m-%d %H.%M.%S')" || return 1
  fi
  ln -s "$DATA" "$docs"
}
use_data_folder || die "Your tournaments could not be copied to the Swiss-Manager folder. Nothing was deleted. If your Mac asks for access to Documents, click Allow, then try again."
tell "percent 100"

# 6. Swiss-Manager, from the official site or a file you supply.
# The version number stored in a Windows program.
program_version() {
  perl -0777 -ne 'if (/\xBD\x04\xEF\xFE\0\0\1\0(.{8})/s) { my ($a, $b) = unpack("VV", $1); printf "%d.%d.%d.%d", $a >> 16, $a & 65535, $b >> 16, $b & 65535 }' "$1" 2>/dev/null || true
}
# Windows programs start with MZ and say where their second header, PE, is.
is_program() {
  perl -e 'open F, "<", $ARGV[0] or exit 1; binmode F; read F, $a, 64; exit 1 unless length $a == 64 && $a =~ /^MZ/;
    seek F, unpack("V", substr $a, 60), 0; read F, $b, 4; exit($b eq "PE\0\0" ? 0 : 1)' "$1"
}
# Versions that work are listed by checksum in versions.txt. Anything else may be
# newer, or damaged, so the user decides.
check_version() {
  local sum; sum="$(sha256 "$1")"
  if grep -q "$sum" "$HERE/versions.txt" 2>/dev/null; then return 0; fi
  if curl -fsSL --connect-timeout 10 --max-time 15 "$VERSIONS_URL" 2>/dev/null | grep -q "$sum"; then return 0; fi
  echo "This Swiss-Manager file is not a tested one: $sum" >>"$LOG"
  [ "$ALLOW_UNTESTED" = 1 ] ||
    ask "untested $(program_version "$1")" "This version of Swiss-Manager is newer than the one we tested. It will probably work, but don't try it right before a tournament." "Install anyway"
}
# The disk image carries a tested copy, for a new installation when the official
# site can't be reached. Never for an update: the copy could be the older one.
use_spare_copy() {
  local spare="$HERE/SwissManagerUniCodeSetup.exe" sum
  [ "$UPDATE" = 0 ] && [ -f "$spare" ] || return 1
  sum="$(sha256 "$spare")"
  [ -n "$sum" ] && grep -q "$sum" "$HERE/versions.txt" || return 1
  echo "The official site could not be reached. Using the copy that came with Setup." >>"$LOG"
  INSTALLER="$spare"
}
# 999 means that no language was chosen yet. Without a choice Swiss-Manager asks
# at every start, so begin with the language of the Mac.
set_language() {
  local key='HKCU\Software\SwissManager' now mac n=1
  now="$("$WINEBIN/wine" reg query "$key" /v LanguageUC 2>/dev/null | grep -o '0x[0-9a-f]*' || true)"
  case "$now" in ""|0x3e7) ;; *) return 0 ;; esac
  mac="$(defaults read -g AppleLanguages 2>/dev/null | sed -n '2s/[^a-zA-Z-]//gp' || true)"
  case "$mac" in
    de*) n=0 ;; fr*) n=3 ;; es*) n=9 ;; pt*) n=14 ;; it*) n=13 ;; ru*) n=12 ;;
    pl*) n=7 ;; tr*) n=4 ;; uk*) n=26 ;; hu*) n=11 ;; cs*) n=5 ;; sv*) n=31 ;;
    ro*) n=20 ;; hr*) n=8 ;; sk*) n=10 ;; sl*) n=2 ;; sr*) n=6 ;; da*) n=29 ;;
    el*) n=15 ;; fa*) n=17 ;; vi*) n=21 ;; zh*) n=25 ;;
  esac
  wine_ reg add "$key" /v LanguageUC /t REG_DWORD /d "$n" /f || true
}
if [ -z "$(find_exe "$PREFIX")" ] || [ -n "$INSTALLER" ] || [ "$UPDATE" = 1 ]; then
  tell "step swiss"
  if [ -z "$INSTALLER" ]; then
    say "Downloading Swiss-Manager"
    INSTALLER="$TMP/SwissManagerUniCodeSetup.exe"
    while :; do
      # The page names the newest file. If it does not answer, use the usual address.
      tell "cancel 1"
      curl -fsSL --connect-timeout 10 --max-time 20 -o "$TMP/page" "$SM_PAGE" >>"$LOG" 2>&1 & CURL_PID=$!
      wait "$CURL_PID" || true
      CURL_PID=""
      LINK="$(cat "$TMP/page" 2>/dev/null | grep -oE 'unload/SwissManagerUniCodeSetup\.exe[^"'"'"' <]*' | head -n 1 || true)"
      URL="$SM_DIRECT"
      if [ -n "$LINK" ]; then URL="https://swiss-manager.at/$LINK"; fi
      # A hotel's login page also counts as a failed download.
      if fetch "$URL" "$INSTALLER" && is_program "$INSTALLER"; then break; fi
      if use_spare_copy; then break; fi
      ask offline "Swiss-Manager could not be downloaded. Check your internet connection. You can also download it yourself and use --installer." "Carry on" || stop
      tell "step swiss"
    done
  fi
  if ! is_program "$INSTALLER"; then
    die "The Swiss-Manager file is damaged or not a Windows program. Try again later."
  fi
  check_version "$INSTALLER" || stop
  tell "step installer"
  say "Installing Swiss-Manager"
  # Its installer has a quiet mode: /q1 shows no questions, /b0 never restarts.
  # 12 means that it worked and Windows would like a restart.
  # It takes seconds. After 5 minutes something is wrong, so show its windows.
  RC=0; N=0
  wine_ "$INSTALLER" /q1 /b0 & QUIET=$!
  while kill -0 "$QUIET" 2>/dev/null; do
    N=$((N + 1)); if [ "$N" -gt 600 ]; then "$WINEBIN/wineserver" -k 2>/dev/null || true; fi
    sleep 0.5
  done
  wait "$QUIET" || RC=$?
  if { [ "$RC" != 0 ] && [ "$RC" != 12 ]; } || [ -z "$(find_exe "$PREFIX")" ]; then
    echo "The quiet installation ended with code $RC." >>"$LOG"
    ask installer "The Swiss-Manager installer opens now. Click through it and keep the suggested folder." "Open the installer" || stop
    tell "step installer"
    wine_ "$INSTALLER" || die "The Swiss-Manager installer did not finish."
  fi
fi
tell "step installer"
EXE="$(find_exe "$PREFIX")"
[ -n "$EXE" ] || die "Swiss-Manager was not found after installation."
set_language
settle
if [ -n "$LICENCE_BEFORE" ] && [ "$(licence "$PREFIX")" != "$LICENCE_BEFORE" ]; then
  die "Your licence activation would have been lost, so everything was put back as it was."
fi

# 7. The macOS app.
say "Creating Swiss-Manager.app"
NEW="$TMP/Swiss-Manager.app"
mkdir -p "$NEW/Contents/MacOS" "$NEW/Contents/Resources"
[ -f "$STARTER" ] || die "The file mac-app/build/Starter is missing. Run ./mac-app/build.sh first."
cp "$STARTER" "$NEW/Contents/MacOS/Swiss-Manager"
chmod 755 "$NEW/Contents/MacOS/Swiss-Manager"
cp "$HERE/versions.txt" "$NEW/Contents/Resources/"
mkdir -p "$NEW/Contents/Resources/arbiter-tools"
cp "$HERE/arbiter-tools/"{index,phone}.html "$NEW/Contents/Resources/arbiter-tools/"
cat >"$NEW/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Swiss-Manager</string>
  <key>CFBundleIdentifier</key><string>$APP_ID</string>
  <key>CFBundleVersion</key><string>$SMM_VERSION</string>
  <key>CFBundleShortVersionString</key><string>$SMM_VERSION</string>
  <key>SMMVersion</key><string>$SMM_VERSION</string>
  <key>NSHumanReadableCopyright</key><string>Mac version made by Amisu Abdulsemiu Omotoyosi. Swiss-Manager by Heinz Herzog.</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleExecutable</key><string>Swiss-Manager</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSArchitecturePriority</key><array><string>arm64</string><string>x86_64</string></array>
  <key>LSMinimumSystemVersion</key><string>12.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <!-- No Dock icon for the starter itself; the Swiss-Manager window has one. -->
  <key>LSUIElement</key><true/>
  <key>CFBundleDocumentTypes</key><array><dict>
    <key>CFBundleTypeName</key><string>Swiss-Manager tournament</string>
    <key>CFBundleTypeRole</key><string>Editor</string>
    <key>LSHandlerRank</key><string>Owner</string>
    <key>CFBundleTypeIconFile</key><string>AppIcon</string>
    <key>LSItemContentTypes</key><array><string>$APP_ID.tournament</string></array>
  </dict></array>
  <key>UTExportedTypeDeclarations</key><array><dict>
    <key>UTTypeIdentifier</key><string>$APP_ID.tournament</string>
    <key>UTTypeDescription</key><string>Swiss-Manager tournament</string>
    <key>UTTypeConformsTo</key><array><string>public.data</string></array>
    <key>UTTypeTagSpecification</key><dict><key>public.filename-extension</key>
      <array><string>tunx</string><string>turx</string><string>tumx</string><string>tutx</string></array></dict>
  </dict></array>
</dict></plist>
PLIST

# Icon: read from the installed program, or a plain chessboard if that fails.
make_icon() {
  rm -rf "$TMP/AppIcon.iconset"
  mkdir -p "$TMP/AppIcon.iconset"
  osascript -l JavaScript "$HERE/mac-app/icon.js" "$TMP/AppIcon.iconset" "$@" >>"$LOG" 2>&1 || return 1
  iconutil -c icns "$TMP/AppIcon.iconset" -o "$NEW/Contents/Resources/AppIcon.icns" >>"$LOG" 2>&1
}
make_icon "$EXE" || make_icon ||
  cp /System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/GenericApplicationIcon.icns \
    "$NEW/Contents/Resources/AppIcon.icns" 2>/dev/null || true
codesign -f -s - "$NEW" >>"$LOG" 2>&1 || true   # a local signature, so macOS can tell if it is damaged

if [ ! -w "$APPS" ]; then APPS="$HOME/Applications"; mkdir -p "$APPS"; fi
place_app() {   # folder
  local app="$1/Swiss-Manager.app"
  # Another account on this Mac may have installed it. The same app works for all.
  if [ -d "$app" ] && [ "$(stat -f %u "$app")" != "$(id -u)" ] &&
    cmp -s "$app/Contents/MacOS/Swiss-Manager" "$NEW/Contents/MacOS/Swiss-Manager"; then return 0; fi
  if [ -e "$app" ]; then rm -rf "$app" 2>/dev/null || return 1; fi
  ditto "$NEW" "$app" && touch "$app"
}
if ! place_app "$APPS"; then
  mkdir -p "$HOME/Applications"
  place_app "$HOME/Applications" || die "The old Swiss-Manager.app could not be replaced."
fi
printf '%s\n' "$EXE" >"$SUPPORT/exe-path"

# Everything worked. After an update the copy stays, for "Go back a version".
FINISHED=1
if [ "$BACKUP_READY" = 1 ]; then
  if [ "$UPDATE" = 1 ] || [ "$WINE_SWAPPED" = 1 ]; then
    rm -rf "$SUPPORT/previous-version"; mv "$BACKUP" "$SUPPORT/previous-version"
  else
    rm -rf "$BACKUP"
  fi
fi
rm -rf "$WINE_OLD" "$WINE_STAMP.old" "$WINE_FILE"
echo "==> Finished" >>"$LOG"
if [ -n "${PDF_NOTE:-}" ]; then tell "note $PDF_NOTE"; fi
tell "ready"
[ "$GUI" = 1 ] || echo "Swiss-Manager is ready. Open it from Applications or Spotlight. ${PDF_NOTE:-}"
