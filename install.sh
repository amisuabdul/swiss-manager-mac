#!/bin/bash
# swiss-manager-mac installer. Unofficial community wrapper.
# Safe to run again: finished steps are skipped, tournament data is kept.
set -Eeuo pipefail   # -E: the ERR trap below also covers functions

SUPPORT="$HOME/Library/Application Support/SwissManagerMac"
PREFIX="$SUPPORT/prefix"
WINE_APP="$SUPPORT/Wine Stable.app"
LOG="$HOME/Library/Logs/SwissManagerMac.log"

WINE_VER="11.0_1"
WINE_SHA256="b50dc50ec7f41d58b115a6b685d4d1315ba3c797bd3aa0f49213f2703cb82388"
# wine-patch/wow64cpu.dll and the Wine file it replaces. See wine-patch/README.md.
PATCH_SHA256="19640b7a8b96c9079dcc0297eb7c66bacd5ee049867463c13166e500c2ba65e2"
STOCK_SHA256="cbbf4d054d5488e19d82ea24e7c280c3408ee43b00fce708d1b559acada9d21e"
HERE="$(cd "$(dirname "$0")" && pwd)"
PATCH="$HERE/wine-patch/wow64cpu.dll"
PDF_SRC="$HERE/pdf-printing"
UI="$HERE/setup-ui"
WINE_BASE="https://github.com/Gcenx/macOS_Wine_builds/releases/download/$WINE_VER"
SM_PAGE="https://swiss-manager.at/download.aspx?lan=1"
SM_DIRECT="https://swiss-manager.at/unload/SwissManagerUniCodeSetup.exe"
# The exact file this project was tested with. Before changing it: test the new
# version, and check that the file is signed by Dipl.-Ing. Heinz Herzog.
SM_VER="15.0.0.17"
SM_SHA256="e9b5eee4536107b6889149b7c9c59ab1e1f808e8cdd5d807e7c3d05a2e674003"
ROSETTA_TERMS="https://www.apple.com/legal/sla/"
APPS="${SMM_APPS_DIR:-/Applications}"   # override only for testing

GUI=0; INSTALLER=""; UPDATE=0; ALLOW_UNTESTED=0
while [ $# -gt 0 ]; do
  case "$1" in
    --gui) GUI=1 ;;
    --installer) INSTALLER="${2:?--installer needs a file path}"; shift ;;
    --update) UPDATE=1 ;;
    --allow-untested) ALLOW_UNTESTED=1 ;;
    -h|--help) cat <<'HELP'
Usage: ./install.sh [options]
  --installer FILE   use a SwissManagerUniCodeSetup.exe you downloaded yourself
  --update           download Swiss-Manager again and install it over the old one
  --allow-untested   do not ask when the Swiss-Manager version is not the tested one
  --gui              show windows instead of Terminal text (used by the .pkg)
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
STATUS="$TMP/status"

# progress PERCENT TEXT [CAN_CANCEL]: what the progress window shows.
progress() {
  [ "$GUI" = 1 ] || return 0
  printf '%s\n%s\n%s\n' "$1" "$2" "${3:-0}" >"$STATUS.new" && mv -f "$STATUS.new" "$STATUS"
}
say() {
  echo "==> $1" >>"$LOG"
  if [ "$GUI" = 1 ]; then progress "${2:--1}" "$1..."; else echo "==> $1"; fi
}
# dialog TEXT BUTTON... : shows a window and prints the clicked button. The first
# button is the safe one: Escape and any error count as that one.
dialog() {
  osascript - "$@" 2>/dev/null <<'AS' || printf '%s\n' "$2"
on run argv
  set theButtons to items 2 thru -1 of argv
  activate
  if (count of theButtons) is 1 then
    display dialog (item 1 of argv) with title "Swiss-Manager Setup" buttons theButtons default button 1
  else
    display dialog (item 1 of argv) with title "Swiss-Manager Setup" buttons theButtons cancel button 1
  end if
  return button returned of result
end run
AS
}
alert() {
  if [ "$GUI" = 1 ]; then dialog "$1" "OK" >/dev/null; else echo "$1"; fi
}
# ask QUESTION YES_BUTTON : succeeds only after a clear yes.
ask() {
  local reply=""
  if [ "$GUI" = 1 ]; then
    [ "$(dialog "$1" "Cancel" "$2")" = "$2" ]
  elif [ -t 0 ]; then
    echo "$1"
    read -r -p "$2? [y/N] " reply || reply=""
    case "$reply" in [Yy]*) return 0 ;; *) return 1 ;; esac
  else
    echo "$1"
    return 1
  fi
}
die() { echo "ERROR: $1" >>"$LOG"; alert "Setup failed: $1 (Details are in Library/Logs/SwissManagerMac.log)"; exit 1; }
stop() { echo "Stopped by the user." >>"$LOG"; [ "$GUI" = 1 ] || echo "Setup was stopped."; exit 0; }
# People send this log to others, so take the user's name out of it.
tidy_log() {
  local me; me="$(id -un)"
  [ -f "$LOG" ] || return 0
  LC_ALL=C sed -E -e "s|$HOME|~|g" -e "s#([Uu]sers[\\\\/]+)$me#\\1~#g" "$LOG" >"$TMP/log" && cat "$TMP/log" >"$LOG"
}

# One setup at a time; always remove temporary downloads.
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
cleanup() {
  if [ -n "$CURL_PID" ]; then kill "$CURL_PID" 2>/dev/null || true; fi
  tidy_log || true
  rm -rf "$TMP" "$LOCK"   # the progress window closes when its file is gone
}
trap cleanup EXIT
trap stop TERM INT
trap 'die "A step stopped unexpectedly (line $LINENO)."' ERR

# Changing Wine or the program while it is open could damage unsaved work.
if pgrep -u "$(id -u)" -f 'SwissManager\.exe' >/dev/null; then
  die "Swiss-Manager is open. Save your tournament, quit Swiss-Manager, then run setup again."
fi

if [ "$GUI" = 1 ]; then
  if [ -f "$SUPPORT/exe-path" ] && [ -z "$INSTALLER" ]; then
    case "$(dialog "Swiss-Manager is already installed. Your tournaments are kept.

Update: download Swiss-Manager from swiss-manager.at again and install it over the old version.
Repair: check the installation and fix what is missing." "Cancel" "Repair" "Update")" in
      Update) UPDATE=1 ;;
      Repair) ;;
      *) stop ;;
    esac
  else
    ask "Setup will download Wine and Swiss-Manager (about 200 MB) and install them. This can take several minutes. A window shows the progress." "Start" || stop
  fi
  progress -1 "Starting..."
  ICON="$(find "$HERE" -maxdepth 1 -name '*.icns' | head -n 1)"
  osascript -l JavaScript "$UI/progress.js" "$STATUS" "$$" "$ICON" >>"$LOG" 2>&1 &
fi

# fetch URL FILE [FROM TO TEXT] : download, moving the progress bar between two
# percentages. The user can cancel meanwhile.
fetch() {
  local total=0 have rc=0 from="${3:-0}" to="${4:-0}" text="${5:-Downloading}"
  if [ "$GUI" = 1 ]; then
    total="$(curl -fsSIL --connect-timeout 30 "$1" 2>/dev/null | tr -d '\r' | awk 'tolower($1) == "content-length:" {n = $2} END {print n + 0}' || echo 0)"
  fi
  curl -fsSL --retry 3 --connect-timeout 30 --speed-limit 1000 --speed-time 60 -o "$2" "$1" >>"$LOG" 2>&1 &
  CURL_PID=$!
  while [ "$GUI" = 1 ] && kill -0 "$CURL_PID" 2>/dev/null; do
    have="$(stat -f %z "$2" 2>/dev/null || echo 0)"
    if [ "$total" -gt 0 ]; then
      progress $((from + (to - from) * have / total)) "$text ($((have / 1000000)) of $((total / 1000000)) MB)" 1
    else
      progress -1 "$text" 1
    fi
    sleep 0.5
  done
  wait "$CURL_PID" || rc=$?
  CURL_PID=""
  return "$rc"
}

# 1. Architecture and Rosetta 2. hw.optional.arm64 is correct even inside Rosetta.
if [ "$(sysctl -n hw.optional.arm64 2>/dev/null || echo 0)" = "1" ]; then
  APPLE_SILICON=1
  say "Apple Silicon Mac detected"
  if ! arch -x86_64 /usr/bin/true 2>/dev/null; then
    TERMS="Swiss-Manager needs Rosetta 2, a free Apple component that is not on this Mac yet. Apple's software licence applies to it:
$ROSETTA_TERMS

Click Agree if you accept Apple's licence. Setup then installs Rosetta 2."
    if [ "$GUI" = 1 ]; then
      while :; do
        case "$(dialog "$TERMS" "Cancel" "Read Licence" "Agree")" in
          Agree) break ;;
          "Read Licence") open "$ROSETTA_TERMS" ;;
          *) stop ;;
        esac
      done
    else
      ask "$TERMS" "Agree" || die "Rosetta 2 is needed. Run setup again in Terminal and accept Apple's licence."
    fi
    say "Installing Rosetta 2"
    softwareupdate --install-rosetta --agree-to-license >>"$LOG" 2>&1 || die "Rosetta 2 could not be installed."
  fi
else
  APPLE_SILICON=0
  say "Intel Mac detected"
fi

# 2. Wine. Homebrew disabled its Wine casks on 2026-09-01, so fetch the same
#    Gcenx build directly and verify its checksum.
WINEBIN="$WINE_APP/Contents/Resources/wine/bin"
if [ ! -x "$WINEBIN/wine" ]; then
  say "Downloading Wine" 2
  fetch "$WINE_BASE/wine-stable-$WINE_VER-macos-x64.tar.xz" "$TMP/wine.tar.xz" 2 60 "Downloading Wine" ||
    fetch "$WINE_BASE/wine-stable-$WINE_VER-osx64.tar.xz" "$TMP/wine.tar.xz" 2 60 "Downloading Wine" ||
    die "Could not download Wine."
  say "Unpacking Wine" 62
  echo "$WINE_SHA256  $TMP/wine.tar.xz" | shasum -a 256 -c - >>"$LOG" 2>&1 || die "Wine checksum mismatch."
  tar -xJf "$TMP/wine.tar.xz" -C "$TMP"
  rm -rf "$WINE_APP"
  mv "$TMP/Wine Stable.app" "$WINE_APP"
  xattr -dr com.apple.quarantine "$WINE_APP" 2>/dev/null || true
fi

# 3. Rosetta 2 fix. Without it Swiss-Manager closes seconds after opening on
#     Apple Silicon, because Rosetta mishandles a 32-bit to 64-bit switch.
sha256() { shasum -a 256 "$1" 2>/dev/null | awk '{print $1}'; }
if [ "$APPLE_SILICON" = 1 ]; then
  TARGET="$WINEBIN/../lib/wine/x86_64-windows/wow64cpu.dll"
  case "$(sha256 "$TARGET")" in
    "$PATCH_SHA256") ;;   # already done
    "$STOCK_SHA256")
      say "Applying the Apple Silicon fix to Wine"
      [ "$(sha256 "$PATCH")" = "$PATCH_SHA256" ] ||
        die "The file wine-patch/wow64cpu.dll is missing or damaged. Download the complete project again."
      if ! { cp "$PATCH" "$TARGET.new" && mv -f "$TARGET.new" "$TARGET"; }; then
        die "Wine could not be patched."
      fi
      ;;
    *) die "Wine is not the expected version. Delete Wine Stable.app in Library/Application Support/SwissManagerMac, then run setup again." ;;
  esac
fi

export WINEPREFIX="$PREFIX" WINEDEBUG=-all MVK_CONFIG_LOG_LEVEL=0
wine_() { "$WINEBIN/wine" "$@" >>"$LOG" 2>&1; }

# 4. Dedicated prefix in Windows 10 mode.
say "Preparing the Windows environment" 70
wine_ wineboot -u || die "Could not create the Wine prefix."
wine_ winecfg -v win10
"$WINEBIN/wineserver" -w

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
  tar -xJf "$PDF_SRC/ghostscript-arm64.tar.xz" -C "$new" 2>>"$LOG" || return 1
  cp "$PDF_SRC/print-to-pdf" "$new/" && chmod 755 "$new/print-to-pdf" || return 1
  xattr -dr com.apple.quarantine "$new" 2>/dev/null || true
  "$new/ghostscript/bin/gs" --version >>"$LOG" 2>&1 || return 1
  rm -rf "$PDF_DIR" && mv "$new" "$PDF_DIR"
}
PDF_NOTE=""
if [ "$APPLE_SILICON" = 1 ] && install_pdf; then
  # Wine runs this with /bin/sh, which fills in $HOME.
  PORT='|"$HOME/Library/Application Support/SwissManagerMac/pdf-printing/print-to-pdf"'
else
  say "Printing to PDF is not available on this Mac"
  PDF_NOTE=" Printing to PDF is not available on this Mac: use Excel export instead."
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

# 5. Tournaments go to ~/Swiss-Manager, which is what "Documents" opens inside
#    Swiss-Manager. The Mac's own Documents folder is often synced to iCloud,
#    which can disturb open files. Older versions of this setup used it, so files
#    from there are copied. The originals are never changed or deleted.
DATA="$HOME/Swiss-Manager"
use_data_folder() {
  local docs="$PREFIX/drive_c/users/$(id -un)/Documents" old part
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
use_data_folder || die "Your tournaments could not be copied to the Swiss-Manager folder. Nothing was deleted. If your Mac asks for access to Documents, click Allow, then run setup again."

# 6. Swiss-Manager, from the official site or a file you supply.
find_exe() {
  find "$PREFIX/drive_c" -type f -iname 'swissmanager*.exe' \
    ! -iname '*setup*' ! -iname '*help*' ! -iname 'unins*' 2>/dev/null | head -n 1
}
# An unknown file may be a newer version, or damaged. The user decides.
check_version() {
  if [ "$(sha256 "$1")" = "$SM_SHA256" ]; then return 0; fi
  echo "Swiss-Manager file is not the tested one: $(sha256 "$1")" >>"$LOG"
  [ "$ALLOW_UNTESTED" = 1 ] ||
    ask "This is not the version of Swiss-Manager that this project was tested with ($SM_VER). It is probably newer. It may not work properly on a Mac.

If you are not sure, or have a tournament soon, click Cancel." "Install Anyway"
}
choose_file() {
  osascript -e 'activate' -e 'POSIX path of (choose file with prompt "Choose the Swiss-Manager setup file you downloaded" of type {"exe"})' 2>/dev/null
}
if [ -z "$(find_exe)" ] || [ -n "$INSTALLER" ] || [ "$UPDATE" = 1 ]; then
  if [ -z "$INSTALLER" ]; then
    say "Downloading Swiss-Manager" 80
    LINK="$(curl -fsSL "$SM_PAGE" 2>>"$LOG" | grep -oE 'unload/SwissManagerUniCodeSetup\.exe[^"'"'"' <]*' | head -n 1 || true)"
    URL="$SM_DIRECT"
    if [ -n "$LINK" ]; then URL="https://swiss-manager.at/$LINK"; fi
    INSTALLER="$TMP/SwissManagerUniCodeSetup.exe"
    if ! fetch "$URL" "$INSTALLER" 80 90 "Downloading Swiss-Manager"; then
      if [ "$GUI" = 0 ]; then die "Could not download Swiss-Manager. Download it yourself and use --installer."; fi
      ask "Swiss-Manager could not be downloaded. You can download it yourself from swiss-manager.at, then choose the file here." "Choose File" || stop
      INSTALLER="$(choose_file)" || stop
    fi
  fi
  [ "$(head -c 2 "$INSTALLER")" = "MZ" ] || die "That file is not a Windows program."
  check_version "$INSTALLER" || stop
  say "Click through the Swiss-Manager installer and keep the suggested folder" 90
  # No "wineserver -w" here: the installer may offer to start Swiss-Manager, and
  # setup would then wait until the user quits it.
  wine_ "$INSTALLER" || die "The Swiss-Manager installer did not finish."
fi
EXE="$(find_exe)"
[ -n "$EXE" ] || die "Swiss-Manager was not found after installation."
printf '%s\n' "$EXE" >"$SUPPORT/exe-path"

# 7. The macOS app.
if [ ! -w "$APPS" ]; then APPS="$HOME/Applications"; mkdir -p "$APPS"; fi
APP="$APPS/Swiss-Manager.app"
say "Creating Swiss-Manager.app" 95
NEW="$TMP/Swiss-Manager.app"
mkdir -p "$NEW/Contents/MacOS" "$NEW/Contents/Resources"

cat >"$NEW/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Swiss-Manager</string>
  <key>CFBundleIdentifier</key><string>org.community.swissmanagermac</string>
  <key>CFBundleVersion</key><string>1.0.0</string>
  <key>CFBundleShortVersionString</key><string>1.0.0</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleExecutable</key><string>launch.sh</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSArchitecturePriority</key><array><string>arm64</string><string>x86_64</string></array>
  <key>LSMinimumSystemVersion</key><string>10.15</string>
  <key>NSHighResolutionCapable</key><true/>
  <!-- No Dock icon for the starter itself; the Swiss-Manager window has one. -->
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST

cat >"$NEW/Contents/MacOS/launch.sh" <<'LAUNCH'
#!/bin/bash
# Starts Swiss-Manager in its own Wine prefix. No Terminal window is involved.
SUPPORT="$HOME/Library/Application Support/SwissManagerMac"
WINE="$SUPPORT/Wine Stable.app/Contents/Resources/wine/bin/wine"
EXE="$(cat "$SUPPORT/exe-path" 2>/dev/null)"
if [ ! -x "$WINE" ] || [ ! -f "$EXE" ]; then
  osascript -e 'display dialog "Swiss-Manager is not set up for this user. Please run the installer again." buttons {"OK"}' >/dev/null
  exit 1
fi
# Only real errors go to the log, so that a crash can be diagnosed.
export WINEPREFIX="$SUPPORT/prefix" WINEDEBUG=err+all,warn+seh,fixme-all MVK_CONFIG_LOG_LEVEL=0
APP_BIN="$(cd "$(dirname "$0")" && pwd)/launch.sh"

# Brings the open Swiss-Manager window to the front. Fails if there is none.
ID="$(defaults read "${APP_BIN%/MacOS/launch.sh}/Info" CFBundleIdentifier)"
show_window() {
  local pid
  pid="$(lsappinfo list | grep -A5 "bundleID=\"$ID\"" | grep 'type="Foreground"' | sed -n 's/.*pid = \([0-9]*\).*/\1/p' | head -n 1)"
  [ -n "$pid" ] || return 1
  osascript -l JavaScript -e "ObjC.import('AppKit'); \$.NSRunningApplication.runningApplicationWithProcessIdentifier($pid).activateWithOptions(3)" >/dev/null 2>&1
  return 0
}
if show_window; then exit 0; fi   # it is already open
cd "$(dirname "$EXE")" || exit 1
mkdir -p "$HOME/Library/Logs"
LOG="$HOME/Library/Logs/SwissManagerMac.log"
# Keep the log from growing for ever (1 MB, one older copy).
if [ "$(stat -f %z "$LOG" 2>/dev/null || echo 0)" -gt 1048576 ]; then mv -f "$LOG" "$LOG.old"; fi
# Makes macOS treat the Wine window as this app: one Dock icon, right name.
export CFProcessPath="$APP_BIN"
nohup "$WINE" "$EXE" >>"$LOG" 2>&1 </dev/null &
STARTED=$!
# People send this log to others: when the program closes, take the user's name out.
tidy_log() {
  local new="$LOG.new"
  LC_ALL=C sed -E -e "s|$HOME|~|g" -e "s#([Uu]sers[\\\\/]+)$(id -un)#\\1~#g" "$LOG" >"$new" && cat "$new" >"$LOG"
  rm -f "$new"
}
(while kill -0 "$STARTED" 2>/dev/null; do sleep 2; done; tidy_log) >/dev/null 2>&1 </dev/null &
# Stay until its window exists, so that an impatient second click does not open
# it twice. Then bring the window to the front and leave.
for _ in $(seq 1 45); do
  sleep 1
  if show_window || ! kill -0 "$STARTED" 2>/dev/null; then break; fi
done
LAUNCH
chmod +x "$NEW/Contents/MacOS/launch.sh"

# Icon: read from the installed program, or a plain chessboard if that fails.
make_icon() {
  rm -rf "$TMP/AppIcon.iconset"
  mkdir -p "$TMP/AppIcon.iconset"
  osascript -l JavaScript "$UI/icon.js" "$TMP/AppIcon.iconset" "$@" >>"$LOG" 2>&1 || return 1
  iconutil -c icns "$TMP/AppIcon.iconset" -o "$NEW/Contents/Resources/AppIcon.icns" >>"$LOG" 2>&1
}
make_icon "$EXE" || make_icon ||
  cp /System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/GenericApplicationIcon.icns \
    "$NEW/Contents/Resources/AppIcon.icns" 2>/dev/null || true

rm -rf "$APP" || die "The old Swiss-Manager.app could not be replaced."
mv "$NEW" "$APP"
touch "$APP"
echo "==> Finished" >>"$LOG"
rm -f "$STATUS"
alert "Swiss-Manager is ready. Open it from Applications or Spotlight.$PDF_NOTE"
