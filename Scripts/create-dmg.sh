#!/bin/bash
# Build a styled drag-to-Applications DMG for Top Notch.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_DISPLAY_NAME="Top Notch"
APP_BUNDLE="${APP_DISPLAY_NAME}.app"
APP_DIR="$ROOT/dist/${APP_BUNDLE}"
DIST="$ROOT/dist"
STAGING="$DIST/dmg-staging"
DMG_RW="$DIST/.${APP_DISPLAY_NAME// /-}-installer-rw.dmg"
BACKGROUND="$ROOT/Resources/Branding/dmg-background-660x400.png"
VOLUME_ICON="$ROOT/Resources/Branding/AppIcon.icns"

SKIP_BUILD=0
for arg in "$@"; do
  case "$arg" in
    --skip-build) SKIP_BUILD=1 ;;
    -h|--help)
      echo "Usage: $0 [--skip-build]"
      echo "  Builds dist/${APP_BUNDLE} (unless --skip-build), then writes dist/Top-Notch-<version>.dmg"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg (try --help)" >&2
      exit 1
      ;;
  esac
done

if [ "$SKIP_BUILD" -eq 0 ]; then
  "$ROOT/Scripts/build-app.sh"
fi

if [ ! -d "$APP_DIR" ]; then
  echo "ERROR: missing $APP_DIR — run ./Scripts/build-app.sh first." >&2
  exit 1
fi

if [ ! -f "$BACKGROUND" ]; then
  echo "Resizing installer background..."
  sips -z 400 660 "$ROOT/Resources/Branding/dmg-background.png" --out "$BACKGROUND" >/dev/null
fi

PLIST="$APP_DIR/Contents/Info.plist"
VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST" 2>/dev/null || echo "0.0.0")"
DMG_PATH="$DIST/Top-Notch-${VERSION}.dmg"
VOLNAME="$APP_DISPLAY_NAME"

echo "Staging installer layout..."
rm -rf "$STAGING"
mkdir -p "$STAGING"
ditto "$APP_DIR" "$STAGING/${APP_BUNDLE}"
ln -sf /Applications "$STAGING/Applications"

echo "Creating read-write disk image..."
rm -f "$DMG_RW" "$DMG_PATH"
hdiutil create \
  -volname "$VOLNAME" \
  -srcfolder "$STAGING" \
  -ov \
  -format UDRW \
  -fs HFS+ \
  "$DMG_RW"

rm -rf "$STAGING"

echo "Mounting and styling installer window..."
MOUNT_OUTPUT="$(hdiutil attach -readwrite -noverify -noautoopen "$DMG_RW")"
VOLUME_PATH="$(echo "$MOUNT_OUTPUT" | tail -1 | sed 's/.*\t//')"

if [ -z "$VOLUME_PATH" ] || [ ! -d "$VOLUME_PATH" ]; then
  echo "ERROR: could not mount $DMG_RW" >&2
  echo "$MOUNT_OUTPUT" >&2
  exit 1
fi

BG_DIR="$VOLUME_PATH/.background"
mkdir -p "$BG_DIR"
cp "$BACKGROUND" "$BG_DIR/background.png"

if [ -f "$VOLUME_ICON" ]; then
  cp "$VOLUME_ICON" "$VOLUME_PATH/.VolumeIcon.icns"
  if command -v SetFile >/dev/null 2>&1; then
    SetFile -a C "$VOLUME_PATH"
  fi
fi

if command -v SetFile >/dev/null 2>&1; then
  SetFile -a V "$BG_DIR"
fi

# Finder window: app icon left, Applications folder right, custom background.
osascript <<APPLESCRIPT
tell application "Finder"
  tell disk "$VOLNAME"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set bounds of container window to {200, 120, 900, 540}
    set theViewOptions to the icon view options of container window
    set arrangement of theViewOptions to not arranged
    set icon size of theViewOptions to 128
    set background picture of theViewOptions to file ".background:background.png"
    set position of item "${APP_BUNDLE}" of container window to {150, 185}
    set position of item "Applications" of container window to {490, 185}
    close
    open
    update without registering applications
    delay 2
  end tell
end tell
APPLESCRIPT

chmod -Rf go-w "$VOLUME_PATH" 2>/dev/null || true
sync
hdiutil detach "$VOLUME_PATH" -quiet

echo "Compressing disk image..."
hdiutil convert "$DMG_RW" -format UDZO -imagekey zlib-level=9 -o "$DMG_PATH"
rm -f "$DMG_RW"

echo "Done: $DMG_PATH"
echo "Install: open the DMG, drag ${APP_DISPLAY_NAME} to Applications."
