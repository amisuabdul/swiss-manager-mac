#!/bin/bash
# Removes Swiss-Manager for Mac. Keeps your data unless you say otherwise.
# Use --purge to delete the Wine environment without being asked.
set -euo pipefail
SUPPORT="$HOME/Library/Application Support/SwissManagerMac"
APPS="${SMM_APPS_DIR:-/Applications}"   # override only for testing
PKG_ID="org.community.swissmanagermac.pkg"

case "${1:-}" in
  ""|--purge) ;;
  -h|--help) echo "Usage: ./uninstall.sh [--purge]   (--purge also deletes the Wine environment)"; exit 0 ;;
  *) echo "Unknown option: $1" >&2; exit 2 ;;
esac
[ "$(id -u)" -ne 0 ] || { echo "Run as your normal user, not with sudo." >&2; exit 1; }
if pgrep -u "$(id -u)" -f 'SwissManager\.exe' >/dev/null; then
  echo "Swiss-Manager is open. Save your tournament, quit it, then run this again." >&2
  exit 1
fi

for app in "$APPS/Swiss-Manager.app" "$HOME/Applications/Swiss-Manager.app" \
           "$APPS/Swiss-Manager Setup.app"; do
  [ -d "$app" ] || continue
  if rm -rf "$app" 2>/dev/null; then echo "Removed $app"
  else echo "Administrator password needed to remove $app"; sudo rm -rf "$app"; fi
done
# Forget the .pkg, if that was used. The Setup app it installed is gone by now.
if [ "$APPS" = "/Applications" ] && pkgutil --pkg-info "$PKG_ID" >/dev/null 2>&1; then
  sudo pkgutil --forget "$PKG_ID" || true
fi

[ -d "$SUPPORT" ] || { echo "Done."; exit 0; }
ANSWER=""
if [ "${1:-}" = "--purge" ]; then
  ANSWER="DELETE"
elif [ -t 0 ]; then
  echo "The folder '$SUPPORT' holds Wine, your settings and licence, and any tournaments saved on drive C:."
  echo "The Swiss-Manager folder in your home folder, with your tournaments and printed PDFs, is not touched."
  read -r -p "Type DELETE to remove it permanently, or press Return to keep it: " ANSWER || ANSWER=""
fi
if [ "$ANSWER" = "DELETE" ]; then
  WINESERVER="$SUPPORT/Wine Stable.app/Contents/Resources/wine/bin/wineserver"
  if [ -x "$WINESERVER" ]; then WINEPREFIX="$SUPPORT/prefix" "$WINESERVER" -k 2>/dev/null || true; fi
  rm -rf "$SUPPORT"
  echo "Deleted $SUPPORT"
else
  echo "Kept $SUPPORT"
fi
