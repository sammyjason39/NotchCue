#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_DISPLAY_NAME="Top Notch"
EXEC_NAME="TopNotch"
APP_DIR="$ROOT/dist/${APP_DISPLAY_NAME}.app"
CONTENTS="$APP_DIR/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"
SWIFT_PRODUCT="TopNotch"

# Build a universal (arm64 + x86_64) binary so the shipped .app runs on both
# Apple Silicon and Intel Macs.
ARCHS=(--arch arm64 --arch x86_64)

if ! xcode-select -p 2>/dev/null | grep -q "Xcode.app"; then
  if [ -d "/Applications/Xcode.app/Contents/Developer" ]; then
    export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
  else
    echo "ERROR: a universal build requires the full Xcode toolchain (xcbuild)," >&2
    echo "       but the active developer directory is the Command Line Tools." >&2
    echo "       Install Xcode, then run: sudo xcode-select -s /Applications/Xcode.app" >&2
    echo "       (or set DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer)." >&2
    exit 1
  fi
fi

if [ ! -f "$ROOT/Resources/Branding/AppIcon.icns" ]; then
  echo "Building app icon..."
  "$ROOT/Scripts/make-app-icon.sh"
fi

echo "Building ${APP_DISPLAY_NAME} (universal: arm64 + x86_64)..."
cd "$ROOT"
swift build -c release "${ARCHS[@]}"

BUILD_DIR="$(swift build -c release "${ARCHS[@]}" --show-bin-path)"

echo "Packaging .app bundle..."
rm -rf "$APP_DIR"
mkdir -p "$MACOS" "$RESOURCES"

cp "$BUILD_DIR/$SWIFT_PRODUCT" "$MACOS/$EXEC_NAME"

echo "Verifying universal binary..."
ARCH_LIST="$(lipo -archs "$MACOS/$EXEC_NAME")"
echo "  architectures: $ARCH_LIST"
for required in arm64 x86_64; do
  if [[ " $ARCH_LIST " != *" $required "* ]]; then
    echo "ERROR: built binary is missing the $required slice (got: $ARCH_LIST)." >&2
    exit 1
  fi
done

cp "$ROOT/Resources/Info.plist" "$CONTENTS/Info.plist"
cp "$ROOT/Resources/Branding/AppIcon.icns" "$RESOURCES/AppIcon.icns"

ENTITLEMENTS="$ROOT/Resources/TopNotch.entitlements"
if [ -f "$ENTITLEMENTS" ]; then
  cp "$ENTITLEMENTS" "$CONTENTS/TopNotch.entitlements"
fi

chmod +x "$MACOS/$EXEC_NAME"

echo "Ad-hoc signing..."
if [ -f "$ENTITLEMENTS" ]; then
  codesign --force --deep --entitlements "$ENTITLEMENTS" --sign - "$APP_DIR"
  echo "Ad-hoc signed with entitlements."
else
  codesign --force --deep --sign - "$APP_DIR"
  echo "Ad-hoc signed (no entitlements file found)."
fi

echo "Done: $APP_DIR"
echo "Run: open \"$APP_DIR\""
