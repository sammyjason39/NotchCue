#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="NotchCue"
BUILD_DIR="$ROOT/.build/release"
APP_DIR="$ROOT/dist/${APP_NAME}.app"
CONTENTS="$APP_DIR/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"

echo "Building ${APP_NAME}..."
cd "$ROOT"
swift build -c release

echo "Packaging .app bundle..."
rm -rf "$APP_DIR"
mkdir -p "$MACOS" "$RESOURCES"

cp "$BUILD_DIR/$APP_NAME" "$MACOS/$APP_NAME"
cp "$ROOT/Resources/Info.plist" "$CONTENTS/Info.plist"
if [ -f "$ROOT/Resources/NotchCue.entitlements" ]; then
  cp "$ROOT/Resources/NotchCue.entitlements" "$CONTENTS/NotchCue.entitlements"
fi

chmod +x "$MACOS/$APP_NAME"

if codesign --force --deep --sign - "$APP_DIR" 2>/dev/null; then
  echo "Ad-hoc signed."
fi

echo "Done: $APP_DIR"
echo "Run: open \"$APP_DIR\""
