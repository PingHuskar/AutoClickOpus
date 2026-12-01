#!/usr/bin/env bash
# Builds AutoClick.app into ./build using SwiftPM (no Xcode project needed).
#   CONFIG=debug ./scripts/build-app.sh      # debug build
#   UNIVERSAL=1 ./scripts/build-app.sh       # arm64 + x86_64
#   SIGN_ID="Developer ID Application: …"    # sign with a specific identity
# By default it signs with "AutoClick Local Signing" (create it once with ./scripts/setup-signing.sh)
# so the Accessibility grant survives rebuilds; without that certificate it falls back to ad-hoc.
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${CONFIG:-release}"
ARCH_FLAGS=()
if [[ "${UNIVERSAL:-0}" == "1" ]]; then ARCH_FLAGS=(--arch arm64 --arch x86_64); fi

echo "→ Compiling ($CONFIG)…"
swift build -c "$CONFIG" ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"}
BIN_DIR="$(swift build -c "$CONFIG" ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} --show-bin-path)"

APP="build/AutoClick.app"
rm -rf "$APP" build/AppIcon.iconset
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/AutoClick" "$APP/Contents/MacOS/AutoClick"
cp Resources/Info.plist "$APP/Contents/Info.plist"

echo "→ Rendering icon…"
"$BIN_DIR/AutoClick" --render-icon build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"

if [[ -z "${SIGN_ID:-}" ]]; then
  LOCAL_HASH="$(security find-certificate -c "AutoClick Local Signing" -Z 2>/dev/null | awk '/SHA-1 hash:/ {print $3; exit}')"
  if [[ -n "$LOCAL_HASH" ]]; then
    SIGN_ID="$LOCAL_HASH"
    echo "→ Signing with 'AutoClick Local Signing'…"
  else
    SIGN_ID="-"
    echo "→ Signing ad-hoc (run ./scripts/setup-signing.sh to keep Accessibility access across rebuilds)…"
  fi
else
  echo "→ Signing with $SIGN_ID…"
fi
codesign --force --options runtime --sign "$SIGN_ID" "$APP"

echo "✓ Built $APP"
