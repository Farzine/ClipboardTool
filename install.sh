#!/bin/bash
#
# Builds Clipboard Tool on this Mac and installs it into /Applications.
#
#   ./install.sh            build + install + open
#   ./install.sh --uninstall  remove the app (your history is kept)
#
# Works with full Xcode or with just Apple's free Command Line Tools.
set -euo pipefail

APP_NAME="Clipboard Tool"
BUNDLE_ID="com.kitegamesstudio.clipboardtool"
VERSION="1.0"
BUILD_NUMBER="1"
MIN_MACOS="14.0"

cd "$(dirname "$0")"
ROOT="$(pwd)"
BUILD_DIR="$ROOT/build"
APP="$BUILD_DIR/$APP_NAME.app"

say() { printf '\033[1;36m→\033[0m %s\n' "$1"; }
fail() { printf '\033[1;31m✗\033[0m %s\n' "$1" >&2; exit 1; }

[[ "$(uname)" == "Darwin" ]] || fail "Run this on your Mac."

quit_running_app() {
  if pgrep -x "$APP_NAME" >/dev/null 2>&1; then
    say "Quitting the running copy of ${APP_NAME}…"
    osascript -e "tell application id \"$BUNDLE_ID\" to quit" >/dev/null 2>&1 || true
    for _ in 1 2 3 4 5; do
      pgrep -x "$APP_NAME" >/dev/null 2>&1 || break
      sleep 1
    done
    pkill -x "$APP_NAME" >/dev/null 2>&1 || true
  fi
}

if [[ "${1:-}" == "--uninstall" ]]; then
  quit_running_app
  rm -rf "/Applications/$APP_NAME.app" "$HOME/Applications/$APP_NAME.app"
  say "Removed $APP_NAME. Your history is still in ~/Library/Containers/$BUNDLE_ID (delete that folder to erase it)."
  exit 0
fi

macos_major="$(sw_vers -productVersion | cut -d. -f1)"
(( macos_major >= 14 )) || fail "$APP_NAME needs macOS 14 Sonoma or later (this Mac has $(sw_vers -productVersion))."

if ! xcrun --find swiftc >/dev/null 2>&1; then
  say "Apple's developer tools are needed. Opening the Command Line Tools installer…"
  xcode-select --install >/dev/null 2>&1 || true
  fail "When that install finishes, run ./install.sh again."
fi

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

build_with_xcode() {
  xcodebuild -version >/dev/null 2>&1 || return 1
  say "Building with Xcode ($(xcodebuild -version | head -1))…"
  if ! xcodebuild -project ClipboardTool.xcodeproj -target ClipboardTool -configuration Release \
      SYMROOT="$BUILD_DIR/xcode" OBJROOT="$BUILD_DIR/xcode-obj" ONLY_ACTIVE_ARCH=YES \
      CODE_SIGN_IDENTITY="-" CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM="" PROVISIONING_PROFILE_SPECIFIER="" \
      build >"$BUILD_DIR/xcodebuild.log" 2>&1; then
    echo "  Xcode build didn't succeed (details in build/xcodebuild.log); using the Swift compiler instead."
    return 1
  fi
  ditto "$BUILD_DIR/xcode/Release/$APP_NAME.app" "$APP"
}

build_with_swiftc() {
  say "Building with the Swift compiler…"
  local arch sdk
  arch="$(uname -m)"
  sdk="$(xcrun --sdk macosx --show-sdk-path)"
  rm -rf "$APP"
  mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

  local sources=()
  while IFS= read -r -d '' file; do sources+=("$file"); done < <(find ClipboardTool -name '*.swift' -print0)

  xcrun swiftc -O -swift-version 5 -parse-as-library -module-name ClipboardTool \
    -target "${arch}-apple-macos${MIN_MACOS}" -sdk "$sdk" \
    "${sources[@]}" -o "$APP/Contents/MacOS/$APP_NAME"

  cat >"$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key><string>en</string>
	<key>CFBundleDisplayName</key><string>$APP_NAME</string>
	<key>CFBundleExecutable</key><string>$APP_NAME</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
	<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
	<key>CFBundleName</key><string>$APP_NAME</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>$VERSION</string>
	<key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
	<key>ITSAppUsesNonExemptEncryption</key><false/>
	<key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
	<key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
	<key>LSUIElement</key><true/>
	<key>NSHighResolutionCapable</key><true/>
	<key>NSHumanReadableCopyright</key><string>© 2026 Kite Games Studio</string>
	<key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST
  printf 'APPL????' >"$APP/Contents/PkgInfo"
  cp Support/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
  cp ClipboardTool/PrivacyInfo.xcprivacy "$APP/Contents/Resources/"
  cp -R Support/Localizations/*.lproj "$APP/Contents/Resources/"

  # Files from a downloaded zip carry quarantine flags; keep them out of the bundle.
  xattr -cr "$APP"
  # Ad-hoc signature with the same sandbox entitlements the App Store build uses.
  codesign --force --options runtime --entitlements Support/ClipboardTool.entitlements --sign - "$APP" >/dev/null
}

build_with_xcode || build_with_swiftc
[[ -d "$APP" ]] || fail "The build didn't produce $APP_NAME.app."
xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true

quit_running_app

DEST="/Applications"
if [[ ! -w "$DEST" ]]; then
  DEST="$HOME/Applications"
  mkdir -p "$DEST"
fi
rm -rf "$DEST/$APP_NAME.app"
ditto "$APP" "$DEST/$APP_NAME.app"
open "$DEST/$APP_NAME.app"

say "Installed $DEST/$APP_NAME.app"
echo "  Look for the clipboard icon in the menu bar, or press ⇧⌘V anywhere."
echo "  Right-click the menu bar icon for Pause and Quit."
