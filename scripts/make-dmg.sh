#!/usr/bin/env bash
# Packages build/AutoClick.app into build/AutoClick-<version>.dmg with a drag-to-Applications layout.
#   ./scripts/make-dmg.sh            # builds the app first, then the DMG
#   SKIP_BUILD=1 ./scripts/make-dmg.sh
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ "${SKIP_BUILD:-0}" != "1" ]]; then ./scripts/build-app.sh; fi

APP="build/AutoClick.app"
[[ -d "$APP" ]] || { echo "error: $APP not found" >&2; exit 1; }

VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")"
DMG="build/AutoClick-$VERSION.dmg"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

echo "→ Creating $DMG…"
rm -f "$DMG"
hdiutil create -volname "AutoClick $VERSION" -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov "$DMG" >/dev/null

# Sign the image with the same identity as the app when available.
HASH="$(security find-certificate -c "AutoClick Local Signing" -Z 2>/dev/null | awk '/SHA-1 hash:/ {print $3; exit}')"
if [[ -n "$HASH" ]]; then codesign --force --sign "$HASH" --identifier dev.autoclick.AutoClick.dmg "$DMG"; fi

hdiutil verify "$DMG" >/dev/null
echo "✓ Built $DMG ($(du -h "$DMG" | cut -f1))"
