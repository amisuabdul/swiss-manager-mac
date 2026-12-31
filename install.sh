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
WINE_BASE="https://github.com/Gcenx/macOS_Wine_builds/releases/download/$WINE_VER"
SM_PAGE="https://swiss-manager.at/download.aspx?lan=1"
SM_DIRECT="https://swiss-manager.at/unload/SwissManagerUniCodeSetup.exe"
APPS="${SMM_APPS_DIR:-/Applications}"   # override only for testing

GUI=0; INSTALLER=""; WITH_BREW=0
while [ $# -gt 0 ]; do
  case "$1" in
    --gui) GUI=1 ;;
    --installer) INSTALLER="${2:?--installer needs a file path}"; shift ;;
    --with-homebrew) WITH_BREW=1 ;;
    -h|--help) cat <<'HELP'
Usage: ./install.sh [options]
  --installer FILE   use a SwissManagerUniCodeSetup.exe you downloaded yourself
                     (also the way to update an existing installation)
  --with-homebrew    install Homebrew without asking, if it is missing
  --gui              show dialogs instead of Terminal text (used by the .pkg)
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

say() {
  echo "==> $1" | tee -a "$LOG"
  if [ "$GUI" = 1 ]; then
    osascript -e "display notification \"$1\" with title \"Swiss-Manager Setup\"" >/dev/null 2>&1 || true
  fi
}
alert() {
  if [ "$GUI" = 1 ]; then
    osascript -e "display dialog \"$1\" with title \"Swiss-Manager Setup\" buttons {\"OK\"} default button 1" >/dev/null 2>&1 || true
  else
    echo "$1"
  fi
}
die() { echo "ERROR: $1" >>"$LOG"; alert "Setup failed: $1 (Details are in Library/Logs/SwissManagerMac.log)"; exit 1; }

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
TMP="$(mktemp -d "${TMPDIR:-/tmp}/smm.XXXXXX")"
trap 'rm -rf "$TMP" "$LOCK"' EXIT
trap 'die "A step stopped unexpectedly (line $LINENO)."' ERR

# Changing Wine or the program while it is open could damage unsaved work.
if pgrep -u "$(id -u)" -f 'SwissManager\.exe' >/dev/null; then
  die "Swiss-Manager is open. Save your tournament, quit Swiss-Manager, then run setup again."
fi

if [ "$GUI" = 1 ]; then
  alert "Setup will now download Wine and Swiss-Manager (about 200 MB). This can take several minutes, and no window is shown while it works. You will see a message when it is ready. Click OK to start."
fi

fetch() { curl -fsSL --retry 3 --connect-timeout 30 -o "$2" "$1" >>"$LOG" 2>&1; }

# 1. Architecture and Rosetta 2. hw.optional.arm64 is correct even inside Rosetta.
if [ "$(sysctl -n hw.optional.arm64 2>/dev/null || echo 0)" = "1" ]; then
  APPLE_SILICON=1
  say "Apple Silicon Mac detected"
  if ! arch -x86_64 /usr/bin/true 2>/dev/null; then
    say "Installing Rosetta 2"
    softwareupdate --install-rosetta --agree-to-license >>"$LOG" 2>&1 || die "Rosetta 2 could not be installed."
  fi
else
  APPLE_SILICON=0
  say "Intel Mac detected"
fi

# 2. Homebrew is optional: it only provides icoutils, which extracts the
#    program's own icon. Without it a drawn chessboard icon is used.
BREW=""
for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  if [ -x "$b" ]; then BREW="$b"; break; fi
done
if [ -z "$BREW" ] && [ "$WITH_BREW" = 0 ] && [ "$GUI" = 0 ] && [ -t 0 ]; then
  echo "Homebrew is not installed. It is optional, and only used for the original app icon."
  read -r -p "Install Homebrew now? [y/N] " REPLY || REPLY=""
  case "$REPLY" in [Yy]*) WITH_BREW=1 ;; esac
fi
if [ -z "$BREW" ] && [ "$WITH_BREW" = 1 ] && [ "$GUI" = 0 ]; then
  say "Installing Homebrew (it may ask for your password)"
  fetch https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh "$TMP/brew.sh"
  /bin/bash "$TMP/brew.sh"
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -x "$b" ]; then BREW="$b"; break; fi
  done
fi
if [ -z "$BREW" ]; then say "Homebrew not found (not required)"; fi

# 3. Wine. Homebrew disabled its Wine casks on 2026-09-01, so fetch the
#    same Gcenx build directly and verify its checksum.
WINEBIN="$WINE_APP/Contents/Resources/wine/bin"
if [ ! -x "$WINEBIN/wine" ]; then
  say "Downloading Wine (large file, please wait)"
  fetch "$WINE_BASE/wine-stable-$WINE_VER-macos-x64.tar.xz" "$TMP/wine.tar.xz" ||
    fetch "$WINE_BASE/wine-stable-$WINE_VER-osx64.tar.xz" "$TMP/wine.tar.xz" ||
    die "Could not download Wine."
  echo "$WINE_SHA256  $TMP/wine.tar.xz" | shasum -a 256 -c - >>"$LOG" 2>&1 || die "Wine checksum mismatch."
  tar -xJf "$TMP/wine.tar.xz" -C "$TMP"
  rm -rf "$WINE_APP"
  mv "$TMP/Wine Stable.app" "$WINE_APP"
  xattr -dr com.apple.quarantine "$WINE_APP" 2>/dev/null || true
fi

# 3b. Rosetta 2 fix. Without it Swiss-Manager closes seconds after opening on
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
say "Preparing the Windows environment"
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
if [ -z "$(find_exe)" ] || [ -n "$INSTALLER" ]; then
  if [ -z "$INSTALLER" ]; then
    say "Downloading Swiss-Manager from swiss-manager.at"
    LINK="$(curl -fsSL "$SM_PAGE" 2>>"$LOG" | grep -oE 'unload/SwissManagerUniCodeSetup\.exe[^"'"'"' <]*' | head -n 1 || true)"
    URL="$SM_DIRECT"
    if [ -n "$LINK" ]; then URL="https://swiss-manager.at/$LINK"; fi
    INSTALLER="$TMP/SwissManagerUniCodeSetup.exe"
    fetch "$URL" "$INSTALLER" || die "Could not download Swiss-Manager. Download it yourself and use --installer."
  fi
  [ "$(head -c 2 "$INSTALLER")" = "MZ" ] || die "That file is not a Windows program."
  alert "The Swiss-Manager installer will now open. Click through it and keep the suggested folder."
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
say "Creating Swiss-Manager.app"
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
# Stay until its window exists, so that an impatient second click does not open
# it twice. Then bring the window to the front and leave.
for _ in $(seq 1 45); do
  sleep 1
  if show_window || ! kill -0 "$STARTED" 2>/dev/null; then break; fi
done
LAUNCH
chmod +x "$NEW/Contents/MacOS/launch.sh"

# Icon. macOS's sips misreads the program's 16-colour icon (it comes out almost
# white), so icotool decodes it. The drawing below runs in JavaScript for
# Automation, which every Mac has. It enlarges the small original without blur,
# or draws a plain chessboard when no original is available.
cat >"$TMP/icon.js" <<'JXA'
ObjC.import('AppKit');
function run(argv) {
  const outDir = argv[0], src = argv[1];
  const art = src ? $.NSImage.alloc.initWithContentsOfFile(src) : null;
  const grey = (w) => $.NSColor.colorWithCalibratedWhiteAlpha(w, 1).setFill;
  [[16, 1], [16, 2], [32, 1], [32, 2], [128, 1], [128, 2], [256, 1], [256, 2], [512, 1], [512, 2]].forEach(([pt, scale]) => {
    const n = pt * scale;
    const rep = $.NSBitmapImageRep.alloc.initWithBitmapDataPlanesPixelsWidePixelsHighBitsPerSampleSamplesPerPixelHasAlphaIsPlanarColorSpaceNameBytesPerRowBitsPerPixel(
      null, n, n, 8, 4, true, false, $.NSCalibratedRGBColorSpace, 0, 0);
    $.NSGraphicsContext.saveGraphicsState;
    const ctx = $.NSGraphicsContext.graphicsContextWithBitmapImageRep(rep);
    $.NSGraphicsContext.setCurrentContext(ctx);
    // White rounded tile with the usual macOS margin.
    const m = Math.round(n * 0.1), w = n - 2 * m;
    $.NSBezierPath.bezierPathWithRoundedRectXRadiusYRadius($.NSMakeRect(m, m, w, w), w * 0.22, w * 0.22).addClip;
    if (art) grey(1); else $.NSColor.colorWithCalibratedRedGreenBlueAlpha(0.93, 0.9, 0.8, 1).setFill;
    $.NSRectFill($.NSMakeRect(m, m, w, w));
    if (art) {
      ctx.setImageInterpolation(n > 32 ? $.NSImageInterpolationNone : $.NSImageInterpolationHigh);
      art.drawInRectFromRectOperationFraction($.NSMakeRect(m, m, w, w), $.NSZeroRect, $.NSCompositingOperationSourceOver, 1);
    } else {
      $.NSColor.colorWithCalibratedRedGreenBlueAlpha(0.18, 0.36, 0.3, 1).setFill;
      const c = w / 4;
      for (let y = 0; y < 4; y++) for (let x = 0; x < 4; x++)
        if ((x + y) % 2 === 0) $.NSRectFill($.NSMakeRect(m + x * c, m + y * c, c, c));
    }
    $.NSGraphicsContext.restoreGraphicsState;
    const name = 'icon_' + pt + 'x' + pt + (scale === 2 ? '@2x' : '') + '.png';
    rep.representationUsingTypeProperties($.NSBitmapImageFileTypePNG, $()).writeToFileAtomically(outDir + '/' + name, true);
  });
}
JXA

# Prints the path of the largest icon picture inside the program.
extract_icon() {
  local bin
  bin="$(dirname "$(command -v wrestool || echo /none/wrestool)")"
  if [ ! -x "$bin/wrestool" ]; then
    [ -n "$BREW" ] || return 1
    bin="$("$BREW" --prefix)/bin"
    if [ ! -x "$bin/wrestool" ]; then
      HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 NONINTERACTIVE=1 \
        "$BREW" install icoutils >>"$LOG" 2>&1 </dev/null || return 1
    fi
  fi
  mkdir -p "$TMP/ico"
  "$bin/wrestool" -x -t 14 "$EXE" >"$TMP/app.ico" 2>>"$LOG" || return 1
  "$bin/icotool" -x -o "$TMP/ico" "$TMP/app.ico" >>"$LOG" 2>&1 || return 1
  # Names look like app_1_32x32x4.png: sort by width, then by colour depth.
  local best
  best="$(find "$TMP/ico" -name '*.png' | sed -E 's/^(.*_([0-9]+)x[0-9]+x([0-9]+)\.png)$/\2 \3 \1/' | sort -k1,1n -k2,2n | tail -n 1 | cut -d' ' -f3-)"
  [ -f "$best" ] && printf '%s\n' "$best"
}
make_icon() {
  rm -rf "$TMP/AppIcon.iconset"
  mkdir -p "$TMP/AppIcon.iconset"
  osascript -l JavaScript "$TMP/icon.js" "$TMP/AppIcon.iconset" "$1" >>"$LOG" 2>&1 || return 1
  iconutil -c icns "$TMP/AppIcon.iconset" -o "$NEW/Contents/Resources/AppIcon.icns" >>"$LOG" 2>&1
}
ART="$(extract_icon || true)"
make_icon "$ART" || make_icon "" ||
  cp /System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/GenericApplicationIcon.icns \
    "$NEW/Contents/Resources/AppIcon.icns" 2>/dev/null || true

rm -rf "$APP" || die "The old Swiss-Manager.app could not be replaced."
mv "$NEW" "$APP"
touch "$APP"
say "Finished"
alert "Swiss-Manager is ready. Open it from Applications or Spotlight.$PDF_NOTE"
