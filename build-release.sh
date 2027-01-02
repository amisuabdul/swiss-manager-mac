#!/bin/bash
# Builds dist/Swiss-Manager-Mac-Installer.dmg. Run on macOS, after
# ./pdf-printing/build.sh. Not signed with an Apple certificate.
set -euo pipefail
[ "$(uname -s)" = "Darwin" ] || { echo "This script needs macOS." >&2; exit 1; }
cd "$(dirname "$0")"
VERSION="$(sed -n 's/^SMM_VERSION="\(.*\)"/\1/p' install.sh)"
grep -qx "setup $VERSION" versions.txt || { echo "versions.txt must say: setup $VERSION" >&2; exit 1; }
[ -f pdf-printing/ghostscript.tar.xz ] || { echo "Run ./pdf-printing/build.sh first." >&2; exit 1; }

# A copy of Swiss-Manager for when its own site can't be reached. Its author,
# Heinz Herzog, agreed to this on 1 January 2027. It is never in the Git repository
# (.gitignore has *.exe), and only a version listed in versions.txt is accepted.
SWISS="dist/SwissManagerUniCodeSetup.exe"
tested() { [ -f "$SWISS" ] && grep -q "^swiss-manager .* $(shasum -a 256 "$SWISS" | cut -d ' ' -f 1)$" versions.txt; }
mkdir -p dist
if ! tested; then
  curl -fsSL --retry 2 --connect-timeout 15 --max-time 600 -o "$SWISS" https://swiss-manager.at/unload/SwissManagerUniCodeSetup.exe
  tested || { echo "swiss-manager.at has a version that is not in versions.txt. Test it first, then add it." >&2; exit 1; }
fi
WORK="$(mktemp -d "${TMPDIR:-/tmp}/smm-build.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
./mac-app/build.sh

APP="$WORK/Swiss-Manager Setup.app"
RES="$APP/Contents/Resources"
mkdir -p "$APP/Contents/MacOS" "$RES/mac-app/build" "$RES/pdf-printing" "$RES/wine-patch" "$RES/arbiter-tools" dist
cp mac-app/build/Setup "$APP/Contents/MacOS/Setup"
cp mac-app/build/Starter "$RES/mac-app/build/"
cp mac-app/icon.js "$RES/mac-app/"
cp install.sh uninstall.sh versions.txt LICENSE NOTICE.md "$SWISS" "$RES/"
cp arbiter-tools/{index,phone}.html "$RES/arbiter-tools/"
cp pdf-printing/{README.md,build.sh,print-to-pdf,ghostscript.tar.xz} "$RES/pdf-printing/"
cp wine-patch/{README.md,COPYING.LIB,build.sh,wow64cpu-rosetta2.patch,wow64cpu.dll} "$RES/wine-patch/"
iconutil -c icns dmg/SetupIcon.iconset -o "$RES/SetupIcon.icns"
cat >"$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Swiss-Manager Setup</string>
  <key>CFBundleIdentifier</key><string>io.github.amisuabdul.swiss-manager-mac.setup</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>SMMVersion</key><string>$VERSION</string>
  <key>NSHumanReadableCopyright</key><string>Copyright 2026 Amisu Abdulsemiu Omotoyosi. GNU AGPL 3 or later.</string>
  <key>LSMinimumSystemVersion</key><string>12.0</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleExecutable</key><string>Setup</string>
  <key>CFBundleIconFile</key><string>SetupIcon</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>LSArchitecturePriority</key><array><string>arm64</string><string>x86_64</string></array>
</dict></plist>
PLIST
codesign -f -s - "$APP"
codesign --verify --strict "$APP"

# dmgbuild (MIT licence) lays out the disk image window without needing Finder.
python3 -m venv "$WORK/venv"
"$WORK/venv/bin/pip" -q install --disable-pip-version-check dmgbuild==1.6.5
tiffutil -cathidpicheck dmg/background.png dmg/background@2x.png -out "$WORK/background.tiff" 2>/dev/null
rm -f dist/Swiss-Manager-Mac-Installer.dmg
"$WORK/venv/bin/dmgbuild" -s dmg/settings.py -D app="$APP" -D icon="$RES/SetupIcon.icns" \
  -D background="$WORK/background.tiff" "Swiss-Manager for Mac" dist/Swiss-Manager-Mac-Installer.dmg >/dev/null
hdiutil verify dist/Swiss-Manager-Mac-Installer.dmg >/dev/null 2>&1
echo "Built dist/Swiss-Manager-Mac-Installer.dmg, version $VERSION"
