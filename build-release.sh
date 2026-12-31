#!/bin/bash
# Builds dist/Swiss-Manager-Mac-Installer.dmg (unsigned). Run on macOS.
set -euo pipefail
[ "$(uname -s)" = "Darwin" ] || { echo "This script needs macOS (pkgbuild and hdiutil)." >&2; exit 1; }
cd "$(dirname "$0")"
VERSION="${VERSION:-1.0.0}"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/smm-build.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

# The package installs a small "Swiss-Manager Setup" app and opens it, so the
# long downloads run as the logged-in user, with visible messages.
SETUP="$WORK/root/Applications/Swiss-Manager Setup.app/Contents"
mkdir -p "$SETUP/MacOS" "$SETUP/Resources" "$WORK/scripts" "$WORK/dmg" dist
cp install.sh uninstall.sh "$SETUP/Resources/"
cp -R wine-patch setup-ui "$SETUP/Resources/"
[ -f pdf-printing/ghostscript-arm64.tar.xz ] || { echo "Run ./pdf-printing/build.sh first." >&2; exit 1; }
mkdir "$SETUP/Resources/pdf-printing"
cp -R pdf-printing/licences "$SETUP/Resources/pdf-printing/"
cp pdf-printing/{README.md,build.sh,parts.txt,print-to-pdf,ghostscript-arm64.tar.xz} "$SETUP/Resources/pdf-printing/"
chmod +x "$SETUP/Resources/"*.sh

cat >"$SETUP/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Swiss-Manager Setup</string>
  <key>CFBundleIdentifier</key><string>org.community.swissmanagermac.setup</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>10.15</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleExecutable</key><string>setup.sh</string>
  <key>CFBundleIconFile</key><string>SetupIcon</string>
  <!-- No Dock icon for the starter itself; the progress window has one. -->
  <key>LSUIElement</key><true/>
  <key>LSArchitecturePriority</key><array><string>arm64</string><string>x86_64</string></array>
</dict></plist>
PLIST

# Our own icon: a plain chessboard.
mkdir "$WORK/SetupIcon.iconset"
osascript -l JavaScript setup-ui/icon.js "$WORK/SetupIcon.iconset"
iconutil -c icns "$WORK/SetupIcon.iconset" -o "$SETUP/Resources/SetupIcon.icns"

cat >"$SETUP/MacOS/setup.sh" <<'SH'
#!/bin/bash
exec /bin/bash "$(dirname "$0")/../Resources/install.sh" --gui
SH
chmod +x "$SETUP/MacOS/setup.sh"

cat >"$WORK/scripts/postinstall" <<'SH'
#!/bin/bash
# Runs as root: start setup as the logged-in user. Setup asks before it installs
# Rosetta.
USER_NAME="$(stat -f %Su /dev/console)"
if [ "$USER_NAME" != "root" ]; then
  launchctl asuser "$(id -u "$USER_NAME")" sudo -u "$USER_NAME" open "/Applications/Swiss-Manager Setup.app"
fi
exit 0
SH
chmod +x "$WORK/scripts/postinstall"

# Stop Installer from "relocating" the app to another copy on disk.
pkgbuild --analyze --root "$WORK/root" "$WORK/component.plist"
plutil -replace 0.BundleIsRelocatable -bool NO "$WORK/component.plist"
pkgbuild --root "$WORK/root" --component-plist "$WORK/component.plist" \
  --scripts "$WORK/scripts" --identifier org.community.swissmanagermac.pkg \
  --version "$VERSION" --install-location / "$WORK/dmg/Install Swiss-Manager.pkg"

# .txt, so a double-click opens them in TextEdit.
cp README.md "$WORK/dmg/Read Me.txt"
cp LICENSE "$WORK/dmg/License.txt"
rm -f dist/Swiss-Manager-Mac-Installer.dmg
hdiutil create -volname "Swiss-Manager for Mac" -srcfolder "$WORK/dmg" \
  -ov -format UDZO dist/Swiss-Manager-Mac-Installer.dmg
echo "Built dist/Swiss-Manager-Mac-Installer.dmg"
