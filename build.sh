#!/usr/bin/env bash
# Builds IdeaBar.app without Xcode (Command Line Tools are enough).
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="IdeaBar"
APP="$DIR/dist/$APP_NAME.app"

rm -rf "$DIR/dist"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "→ compiling…"
swiftc -O \
  -target arm64-apple-macos13.0 \
  "$DIR/Sources/"*.swift \
  -o "$APP/Contents/MacOS/$APP_NAME" \
  -framework AppKit -framework SwiftUI -framework Carbon

cp "$DIR/Resources/Info.plist" "$APP/Contents/Info.plist"

echo "→ signing (ad-hoc)…"
codesign --force --sign - "$APP" >/dev/null 2>&1 || echo "  (ad-hoc signing skipped)"

echo "✓ built: $APP"
echo
echo "Run it:   open \"$APP\""
echo "Install:  cp -R \"$APP\" /Applications/"
