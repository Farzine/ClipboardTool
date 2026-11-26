# Clipboard Tool for macOS

A menu bar clipboard manager modeled on the Clipboard Tool extension: searchable history,
favorites, bulk actions, editing, password skipping, import/export and a global shortcut.
Native Swift/SwiftUI, sandboxed, and set up for the Mac App Store.

- **Requires:** macOS 14 Sonoma or later (Apple silicon or Intel)
- **Bundle ID:** `com.kitegamesstudio.clipboardtool`

---

## 1. Install it on your Mac (2 minutes)

1. Unzip the project somewhere, e.g. `~/Developer/ClipboardTool`.
2. Open **Terminal** in that folder and run:

   ```bash
   ./install.sh
   ```

The script builds the app, copies **Clipboard Tool.app** into `/Applications` and opens it.

- If you have **Xcode**, the script builds with it. If not, it uses Apple's free
  **Command Line Tools**. When they're missing, a macOS installer pops up. Finish it, then run
  `./install.sh` again.
- Run `./install.sh` again any time to rebuild after changing the code.
- `./install.sh --uninstall` removes the app. Your history stays in
  `~/Library/Containers/com.kitegamesstudio.clipboardtool`.

**First launch:** the window opens once from the menu bar. After that, use the clipboard icon in
the menu bar or press **⇧⌘V** anywhere. Right-click the icon for Pause / Settings / Quit.
If macOS asks whether Clipboard Tool may paste from other apps, choose **Allow**. A clipboard
manager needs this to work.

## 2. Features

| Area | What it does |
|---|---|
| History | Every text you copy, newest first, with a "COPIED" badge on what's on the clipboard now, the time since you copied it, and the character count |
| Search | Live search across all items (⌘F) |
| Tabs | **All**, **Favorites** (never auto-deleted), **Shortcuts** (record your global hotkey + key reference) |
| Row actions | Click to copy · ☆ favorite · 🗑 delete (with Undo) · ✎ edit · right-click menu |
| Bulk actions | Select all · favorite · copy as one item · merge into one item · delete |
| + button | Add your own item (snippets, templates) |
| Keyboard | ↑ ↓ move · ↩ copy & close · ⌘1–⌘9 copy item N · ⌘D favorite · ⌘E edit · ⌘⌫ delete · Esc close |
| Settings › General | Item count on the menu bar icon · save empty items · skip passwords · launch at login · theme · import/export |
| Settings › Storage | History limit (favorites don't count) · delete items older than N hours/days/weeks/months · clear history |
| Settings › Language | English, বাংলা, Español, Français, Deutsch, or follow the system |
| Privacy | Copies from password managers (1Password, Bitwarden and others) are never read. Text that looks like a password, API key, token or private key is skipped. Everything stays on the Mac. |

## 3. Publish to the Mac App Store

The project is already set up for App Store review: App Sandbox, Hardened Runtime, privacy
manifest, app category, encryption declaration, an app icon and 5 languages.
See **[APP_STORE_SUBMISSION.md](APP_STORE_SUBMISSION.md)** for the full checklist, the store
listing text and the notes for App Review.

Short version:

1. Join the [Apple Developer Program](https://developer.apple.com/programs/) ($99/year).
2. In `ClipboardTool/App/AppInfo.swift`, set `supportEmail`. After step 4, also set `appStoreID`.
3. Open `ClipboardTool.xcodeproj` in Xcode. Go to target **ClipboardTool** › **Signing & Capabilities** and pick your **Team**.
4. In [App Store Connect](https://appstoreconnect.apple.com), go to **Apps › + › New App**, choose macOS, name it **Clipboard Tool**, and pick bundle ID `com.kitegamesstudio.clipboardtool`.
5. In Xcode, choose **Product › Archive**, then **Distribute App › App Store Connect › Upload**.
6. Fill in the listing, attach the build, and click **Submit for Review**.

## 4. Project layout

```
ClipboardTool.xcodeproj        Xcode project (Xcode 16 or later; folders auto-sync)
ClipboardTool/                 All app code and resources
  App/                         Entry point, menu bar item + popover, constants
  Model/                       History model, settings, item type
  Services/                    Clipboard monitor, hotkey, password detector, storage, import/export
  Views/                       SwiftUI screens
  Assets.xcassets              App icon + accent color
  Localizable.xcstrings        Translations (en, bn, es, fr, de)
  PrivacyInfo.xcprivacy        Privacy manifest
Support/                       Info.plist, entitlements, .icns and .strings used by install.sh
install.sh                     Build + install script
```

To change the version, edit **MARKETING_VERSION** / **CURRENT_PROJECT_VERSION** in Xcode. If you
use `install.sh` without Xcode, also edit `VERSION` / `BUILD_NUMBER` at the top of the script.
Every upload to App Store Connect needs a higher build number.

## 5. Troubleshooting

- **No menu bar icon.** It may be hidden behind the notch or by a menu bar manager. Press ⇧⌘V,
  or open the app again from Applications to bring up the window.
- **⇧⌘V does nothing.** Another app may already use it. Pick a different shortcut in the
  **Shortcuts** tab.
- **Nothing gets saved.** Check that the switch at the top is on. Then check that
  Clipboard Tool is allowed under System Settings › Privacy & Security › Paste from Other Apps
  (newer macOS versions).
- **Build failed with Xcode.** See `build/xcodebuild.log`. The script then retries with the
  Swift compiler automatically.
