#!/bin/bash
#
# Records and edits the Clipboard Tool demo video and README GIF.
#
#   ./scripts/make_demo.sh
#
# Output: docs/media/demo.mp4 (1920×1080, 30 fps, H.264) and docs/media/demo.gif (≈10 s loop).
#
# Needs only built-in macOS tools (screencapture, swift, python3). Before running:
#   1. ./install.sh  (the demo drives /Applications/Clipboard Tool.app)
#   2. System Settings › Privacy & Security: allow the app you run this from (Terminal,
#      iTerm, VS Code…) under BOTH "Screen & System Audio Recording" and "Accessibility".
#   3. Don't touch the mouse or keyboard while it runs (about two minutes). A plain gradient
#      (scripts/demo/backdrop.swift) covers the main display during the recording, so your own
#      windows aren't captured.
#
# Your real history, settings and clipboard are backed up first and restored when the script
# exits, even if it fails. The demo uses sample data from scripts/demo/seed.py.
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$(pwd)"
BUNDLE_ID="com.kitegamesstudio.clipboardtool"
APP="/Applications/Clipboard Tool.app"
DATA="$HOME/Library/Containers/$BUNDLE_ID/Data/Library"
HISTORY="$DATA/Application Support/Clipboard Tool/history.json"
PREFS_DOMAIN="$DATA/Preferences/$BUNDLE_ID"
BACKUP="$HOME/ClipboardTool-demo-backup-$(date +%Y%m%d-%H%M%S)"
WORK="$(mktemp -d -t clipboardtool-demo)"
OUT="$ROOT/docs/media"
ICON="$ROOT/ClipboardTool/Assets.xcassets/AppIcon.appiconset/icon_256x256@2x.png"

say() { printf '\033[1;36m→\033[0m %s\n' "$1"; }
fail() { printf '\033[1;31m✗\033[0m %s\n' "$1" >&2; exit 1; }

# MARK: - Preflight

[[ -d "$APP" ]] || fail "Install the app first: ./install.sh"
if [[ "$(echo 'import ApplicationServices; print(AXIsProcessTrusted())' | swift - 2>/dev/null)" != "true" ]]; then
  fail "Accessibility is off. Allow the app running this script in System Settings › Privacy & Security › Accessibility, then run again."
fi
if [[ "$(echo 'import CoreGraphics; print(CGPreflightScreenCaptureAccess())' | swift - 2>/dev/null)" != "true" ]]; then
  fail "Screen Recording is off. Allow the app running this script in System Settings › Privacy & Security › Screen & System Audio Recording, then run again."
fi

say "Compiling helpers…"
xcrun swiftc -O scripts/demo/drive.swift -o "$WORK/drive" 2>/dev/null
xcrun swiftc -O scripts/demo/backdrop.swift -o "$WORK/backdrop" 2>/dev/null
xcrun swiftc -O scripts/demo/add_audio.swift -o "$WORK/add_audio" 2>/dev/null
DRIVE="$WORK/drive"
BACKDROP_PID=""

# MARK: - Back up and restore the user's data

quit_app() {
  osascript -e "tell application id \"$BUNDLE_ID\" to quit" >/dev/null 2>&1 || true
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    pgrep -x "Clipboard Tool" >/dev/null 2>&1 || return 0
    sleep 0.5
  done
  pkill -x "Clipboard Tool" >/dev/null 2>&1 || true
}

mkdir -p "$BACKUP"
quit_app
[[ -f "$HISTORY" ]] && cp -p "$HISTORY" "$BACKUP/history.json"
defaults export "$PREFS_DOMAIN" "$BACKUP/prefs.plist" >/dev/null 2>&1 || true
pbpaste >"$BACKUP/clipboard.txt" 2>/dev/null || true
say "Backed up your history and settings to $BACKUP"

restore() {
  local status=$?
  [[ -n "$BACKDROP_PID" ]] && kill "$BACKDROP_PID" 2>/dev/null
  quit_app
  if [[ -f "$BACKUP/history.json" ]]; then
    cp -p "$BACKUP/history.json" "$HISTORY"
  else
    rm -f "$HISTORY"
  fi
  defaults delete "$PREFS_DOMAIN" >/dev/null 2>&1 || true
  [[ -f "$BACKUP/prefs.plist" ]] && defaults import "$PREFS_DOMAIN" "$BACKUP/prefs.plist"
  pbcopy <"$BACKUP/clipboard.txt" 2>/dev/null || true
  open "$APP"
  rm -rf "$WORK"
  # The backup holds your real history and clipboard in plain text: keep it only if something went wrong.
  if [[ $status -eq 0 ]] && { [[ ! -f "$BACKUP/history.json" ]] || cmp -s "$BACKUP/history.json" "$HISTORY"; }; then
    rm -rf "$BACKUP"
    say "Restored your history and settings."
  else
    echo "  Restored your history and settings (backup kept in $BACKUP)."
  fi
}
trap restore EXIT

# MARK: - Sample data

mkdir -p "$(dirname "$HISTORY")"
python3 -I scripts/demo/seed.py "$HISTORY" >/dev/null
defaults write "$PREFS_DOMAIN" appearance -string light
defaults write "$PREFS_DOMAIN" captureEnabled -bool true
defaults write "$PREFS_DOMAIN" hasLaunchedBefore -bool true
defaults write "$PREFS_DOMAIN" languageOverride -string en
defaults write "$PREFS_DOMAIN" AppleLanguages -array en
defaults delete "$PREFS_DOMAIN" hotKey >/dev/null 2>&1 || true
defaults delete "$PREFS_DOMAIN" hotKeyDisabled >/dev/null 2>&1 || true
printf 'Clipboard Tool demo' | pbcopy
open "$APP"
sleep 2.5

# MARK: - Geometry

"$WORK/backdrop" &
BACKDROP_PID=$!
disown "$BACKDROP_PID" # no "Terminated" message when it's stopped
sleep 1.5

# The menu bar item's frame, from the Accessibility API ("x, y, w, h").
ITEM="$(osascript -e 'tell application "System Events" to tell process "Clipboard Tool" to get {position, size} of menu bar item 1 of menu bar 2' 2>/dev/null)" \
  || fail "Can't find the menu bar icon. Leave full-screen apps and show the desktop on the main display."
IFS=', ' read -r SX SY SW SH <<<"$ITEM"
read -r DW DH < <("$DRIVE" screen)
RW=1440; RH=810
if (( DW < RW )); then RW=$DW; RH=$(( DW * 9 / 16 )); fi
RX=$(( SX + SW / 2 - RW / 2 ))
(( RX < 0 )) && RX=0
(( RX + RW > DW )) && RX=$(( DW - RW ))

# Points inside the popover window, measured from its top-left corner (640×600 content).
WX=0; WY=0
locate() {
  local _try
  for _try in 1 2 3 4 5 6 7 8 9 10; do
    read -r WX WY _ _ _ < <("$DRIVE" window) && return 0
    sleep 0.3
  done
  fail "The Clipboard Tool window didn't open."
}
click() { "$DRIVE" click $(( WX + $1 )) $(( WY + $2 )); }
TAB_ALL=(380 91); TAB_FAVORITES=(473 91); TAB_SHORTCUTS=(590 91)
ROW1_CHECK=(50 190); ROW2_CHECK=(50 233); MERGE=(146 146)
SET_GENERAL=(127 123); SET_STORAGE=(241 123); SET_LANGUAGE=(364 123); THEME_PICKER=(505 428)

# MARK: - Storyboard

# Virtual key codes: 9 V, 2 D, 14 E, 43 comma, 36 Return, 53 Esc, 125 down arrow.
key() { "$DRIVE" key "$@"; }
type_slowly() { "$DRIVE" type "$1"; }
now() { perl -MTime::HiRes=time -e 'printf "%.2f\n", time'; }
T0=0; STEP_START=0; STEP_TEXT=""
CAPTIONS="$WORK/captions.tsv"
: >"$CAPTIONS"
step() { STEP_START=$(echo "$(now) - $T0" | bc); STEP_TEXT="$1"; }
done_step() { printf '%s\t%s\t%s\n' "$STEP_START" "$(echo "$(now) - $T0" | bc)" "$STEP_TEXT" >>"$CAPTIONS"; }

# screencapture can't be stopped early without losing the file, so record a fixed length;
# compose.swift trims the idle tail after the last step.
RECORD_SECONDS=70
say "Recording ${RW}×${RH} at $RX,0 — hands off the mouse and keyboard…"
screencapture -v -k -x -V "$RECORD_SECONDS" -R "$RX,0,$RW,$RH" "$WORK/raw.mov" &
RECORDER=$!
T0=$(now)
sleep 1.5

step "Press ⇧⌘V to open it from any app"
key 9 cmd,shift
sleep 1.2; locate; sleep 1.3
done_step

step "Copy anything — it shows up instantly"
for text in "https://www.apple.com/macos/" "Quarterly report — final draft" "npm run build && npm test"; do
  "$DRIVE" copy "$text"
  sleep 1.7
done
sleep 0.8
done_step

step "Search as you type"
type_slowly "git"
sleep 2
key 53 # Esc clears the search
sleep 1
done_step

step "Star favorites with ⌘D"
key 125; sleep 0.4
key 125; sleep 0.4
key 125; sleep 0.6 # the 4th item, a sample that isn't a favorite yet
key 2 cmd
sleep 2
done_step

step "Favorites live in their own tab"
click "${TAB_FAVORITES[@]}"
sleep 2.8
done_step

step "Select items and merge them"
click "${TAB_ALL[@]}"; sleep 1
click "${ROW1_CHECK[@]}"; sleep 0.7
click "${ROW2_CHECK[@]}"; sleep 1.2
click "${MERGE[@]}"
sleep 2.5
done_step

step "Edit any item with ⌘E"
key 14 cmd; sleep 1.2
key 125 cmd; sleep 0.3 # caret to the end
type_slowly " (edited)"
sleep 0.8
key 36 cmd # ⌘↩ saves
sleep 2
done_step

step "Settings: General, Storage and Language"
key 43 cmd; sleep 2
click "${SET_STORAGE[@]}"; sleep 2.2
click "${SET_LANGUAGE[@]}"; sleep 2.2
click "${SET_GENERAL[@]}"; sleep 1
done_step

step "Light, dark or match the system"
click "${THEME_PICKER[@]}"; sleep 0.8
type_slowly d; sleep 0.3; key 36; sleep 2.6
click "${THEME_PICKER[@]}"; sleep 0.8
type_slowly l; sleep 0.3; key 36; sleep 1.6
done_step

step "Every shortcut in one place"
key 53; sleep 0.8 # Esc closes settings
click "${TAB_SHORTCUTS[@]}"
sleep 3.5
done_step

step "Press Esc to close"
key 53
sleep 2
done_step

say "Finishing the recording…"
wait "$RECORDER"
[[ -s "$WORK/raw.mov" ]] || fail "The recording is empty. Check the Screen Recording permission."

# MARK: - Post-production

say "Editing…"
mkdir -p "$OUT"
GIF_START=$(head -1 "$CAPTIONS" | cut -f1)
swift scripts/demo/compose.swift "$WORK/raw.mov" "$CAPTIONS" "$ICON" "$OUT/demo.mp4" "$OUT/demo.gif" \
  "$(echo "$GIF_START - 0.3" | bc)" 10
# Soundtrack: music that changes chord with each caption, plus a sound on every UI action.
"$WORK/add_audio" "$OUT/demo.mp4" "$WORK/demo-sound.mp4"
mv "$WORK/demo-sound.mp4" "$OUT/demo.mp4"
say "Done: $OUT/demo.mp4 and $OUT/demo.gif"
