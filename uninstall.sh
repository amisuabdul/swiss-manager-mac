#!/bin/bash
# Removes Swiss-Manager for Mac. Tournaments in ~/Swiss-Manager are never touched.
# Used by the Remove button in Setup. Exit code 3 means Swiss-Manager is open.
set -euo pipefail
SUPPORT="$HOME/Library/Application Support/SwissManagerMac"
APPS="${SMM_APPS_DIR:-/Applications}"   # override only for testing
OLD_PKG="org.community.swissmanagermac.pkg"   # the first test version was a package

MODE="${1:-}"
case "$MODE" in
  ""|--purge|--keep-licence) ;;
  -h|--help) cat <<'HELP'
Usage: ./uninstall.sh [option]
  --keep-licence   remove the apps and Wine; keep your licence activation and settings
  --purge          remove those as well; this cannot be undone
Without an option it asks.
HELP
    exit 0 ;;
  *) echo "Unknown option: $MODE" >&2; exit 2 ;;
esac
[ "$(id -u)" -ne 0 ] || { echo "Run as your normal user, not with sudo." >&2; exit 1; }
if pgrep -u "$(id -u)" -f 'SwissManager\.exe' >/dev/null; then
  echo "Swiss-Manager is open. Save your tournament, quit it, then run this again." >&2
  exit 3
fi
if [ -z "$MODE" ]; then
  echo "Your tournaments and printed lists in ~/Swiss-Manager are kept."
  ANSWER=""
  if [ -t 0 ]; then read -r -p "Also delete your licence activation and settings? Type DELETE, or press Return to keep them: " ANSWER || true; fi
  if [ "$ANSWER" = "DELETE" ]; then MODE="--purge"; else MODE="--keep-licence"; fi
fi

WINESERVER="$SUPPORT/Wine Stable.app/Contents/Resources/wine/bin/wineserver"
if [ -x "$WINESERVER" ]; then WINEPREFIX="$SUPPORT/prefix" "$WINESERVER" -k 2>/dev/null || true; sleep 1; fi

# Tournaments saved on drive C: would go with it, so copy them out first.
if [ "$MODE" = "--purge" ] && [ -d "$SUPPORT/prefix/drive_c" ]; then
  RESCUE="$HOME/Swiss-Manager/From drive C"
  while IFS= read -r file; do
    mkdir -p "$RESCUE"
    name="$(basename "$file")"; target="$RESCUE/$name"; n=2
    while [ -e "$target" ]; do target="$RESCUE/$n $name"; n=$((n + 1)); done
    cp -p "$file" "$target" || { echo "Could not copy $name. Nothing was deleted." >&2; exit 1; }
    echo "Copied $name to $RESCUE"
  done < <(find "$SUPPORT/prefix/drive_c" -type f \( -iname '*.tunx' -o -iname '*.turx' -o -iname '*.tumx' -o -iname '*.tutx' \))
fi
if [ "$MODE" = "--purge" ]; then
  rm -rf "$SUPPORT"
  echo "Deleted Wine, the licence activation and settings."
else
  # Everything here can be downloaded again. "prefix" holds the activation.
  rm -rf "$SUPPORT/Wine Stable.app" "$SUPPORT/wine-version" "$SUPPORT/pdf-printing" "$SUPPORT/previous-version" \
    "$SUPPORT/exe-path" "$SUPPORT/last-print" "$SUPPORT/starter.pid" "$SUPPORT"/wine-*.part
  echo "Deleted Wine. Kept the licence activation and settings."
fi

FAILED=0
for app in "$APPS/Swiss-Manager.app" "$HOME/Applications/Swiss-Manager.app" \
           "$HOME/Applications/Swiss-Manager Setup.app" "$APPS/Swiss-Manager Setup.app"; do
  [ -d "$app" ] || continue
  if rm -rf "$app" 2>/dev/null; then echo "Removed $app"
  elif [ -t 0 ]; then echo "Administrator password needed to remove $app"; sudo rm -rf "$app"
  else FAILED=1; echo "Could not remove $app. It belongs to another account." >&2; fi
done
if [ -t 0 ] && [ "$APPS" = "/Applications" ] && pkgutil --pkg-info "$OLD_PKG" >/dev/null 2>&1; then
  sudo pkgutil --forget "$OLD_PKG" || true
fi
exit "$FAILED"
