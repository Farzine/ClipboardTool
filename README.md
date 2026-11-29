<div align="center">

<img src="docs/media/icon.png" width="128" height="128" alt="Clipboard Tool app icon">

# Clipboard Tool

**Everything you copy, one shortcut away: a fast, private clipboard history in your Mac's menu bar.**

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&logoColor=white)
![Swift 5](https://img.shields.io/badge/Swift-5-F05138?logo=swift&logoColor=white)
![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-0A84FF)
![Mac App Store ready](https://img.shields.io/badge/Mac%20App%20Store-ready-48A5BD)
![License: MIT](https://img.shields.io/badge/license-MIT-lightgrey)

<img src="docs/media/demo.gif" width="720" alt="Clipboard Tool demo: open with ⇧⌘V, copy, search">

<img src="docs/media/screenshot-light.png" width="360" alt="History in light mode">
<img src="docs/media/screenshot-dark.png" width="360" alt="History in dark mode">
<img src="docs/media/screenshot-settings.png" width="360" alt="Settings">

[Watch the full demo with sound (MP4)](docs/media/demo.mp4)

</div>

---

## Features

### Capture

- Saves every piece of text you copy, newest first. A **COPIED** badge marks what's on the clipboard now.
- Each row shows how long ago you copied it and its character count.
- One switch pauses and resumes capturing. The menu bar icon dims while capturing is paused.
- Optional item count next to the menu bar icon.

### Organize

- Live search across the whole history.
- **All**, **Favorites** and **Shortcuts** tabs. Favorites are never deleted automatically.
- Row actions: click to copy, star, delete (with **Undo**), edit, and a right-click menu.
- Bulk actions: select all, then favorite, copy as one item, merge into one item, or delete.
- The **+** button adds your own items, such as snippets and templates.
- Import and export the history as JSON.

### Keyboard

- A global shortcut opens it from any app (default **⇧⌘V**, or record your own).
- Full keyboard control inside the window. See [Usage](#usage).

### Private by design

- Everything stays on your Mac, with no network access, no analytics and no account.
- Copies that password managers mark as private are never read.
- A built-in secret detector skips text that looks like a password, API key or token.

## Install

### With the install script

```bash
./install.sh
```

The script builds the app, copies **Clipboard Tool.app** to `/Applications` and opens it.
It uses Xcode when it's installed, and Apple's free Command Line Tools when it isn't. If the tools
are missing, macOS shows an installer. Finish it, then run the script again.

```bash
./install.sh --uninstall   # removes the app; your history stays in ~/Library/Containers/com.kitegamesstudio.clipboardtool
```

### With Xcode

1. Open `ClipboardTool.xcodeproj` (Xcode 16 or later).
2. Select the **ClipboardTool** scheme and press **⌘R**.

On first launch the window opens once from the menu bar. If macOS asks whether Clipboard Tool may
paste from other apps, choose **Allow**. A clipboard manager needs this to work.

## Usage

Click the clipboard icon in the menu bar or press **⇧⌘V** anywhere. Click an item to copy it,
then press **⌘V** in any app to paste. Right-click the menu bar icon for **Open**, **Pause
Capturing**, **Settings…** and **Quit**.

| Shortcut | Action |
| --- | --- |
| **⇧⌘V** | Open Clipboard Tool from any app (changeable) |
| **↑** / **↓** | Move between items |
| **↩** | Copy the highlighted item and close |
| **⌘1** … **⌘9** | Copy item 1 to 9 and close |
| **⌘F** | Search |
| **⌘D** | Add or remove from favorites |
| **⌘E** | Edit the highlighted item |
| **⌘⌫** | Delete the highlighted item |
| **⌘,** | Open settings |
| **⌘W** | Close the window |
| **Esc** | Clear the search, or close |
| **⌘↩** / **Esc** | Save or cancel in the editor |

## Privacy

- **Local only.** The history and settings live only in the app's sandbox folder
  (`~/Library/Containers/com.kitegamesstudio.clipboardtool`). The app makes no network
  connections and has no analytics, ads or third-party SDKs.
- **Password managers are excluded.** Copies marked with `org.nspasteboard.ConcealedType`
  (1Password, Bitwarden and others) are never read. Transient and auto-generated pasteboard
  items are ignored too.
- **Secret detector.** With **Skip passwords** on (the default), text that looks like a credential
  isn't saved. That covers known token formats (GitHub, Stripe, AWS, Slack, Google, JWT and more),
  `password: …` / `API_KEY=…` / `Bearer …` lines, URLs with embedded passwords, and short
  high-entropy strings.

Read the full [privacy policy](PRIVACY.md).

## Settings

| Tab | Setting | What it does |
| --- | --- | --- |
| General | Item count on the icon | Shows the number of saved items next to the menu bar icon |
| General | Empty items | Also saves copies that contain only spaces or nothing |
| General | Skip passwords | Doesn't save text that looks like a password or an access key |
| General | Launch at login | Starts Clipboard Tool when you log in |
| General | Theme | Light, Dark, or the same as your system |
| General | Your data | Import or export the history as a JSON file |
| Storage | History limit | The most items to keep. Favorites don't count. |
| Storage | Delete old items | Deletes items older than N hours, days, weeks or months |
| Storage | Clear history | Deletes everything except favorites, with Undo |
| Language | Language | System default, English, বাংলা, Español, Français or Deutsch (takes effect after a restart) |

The **Shortcuts** tab records the global shortcut. Click the box, then press a combination that
includes ⌘, ⌥ or ⌃.

## Architecture

Native Swift 5 with SwiftUI views hosted in an AppKit `NSPopover`. There are no third-party
dependencies.

| Module | Responsibility |
| --- | --- |
| `App/` | `AppDelegate` (launch, main menu), `StatusBarController` (menu bar item, popover, in-window keys, import/export panels), `AppInfo` |
| `Model/` | `AppModel` (history, selection, search, undo, retention), `Preferences` (UserDefaults), `ClipItem` |
| `Services/` | `ClipboardMonitor` (pasteboard polling), `SecretDetector`, `HistoryPersistence` (JSON), `HistoryTransfer` (import/export), `HotKeyCenter` (Carbon global hotkey), launch-at-login and relaunch helpers |
| `Views/` | SwiftUI screens, plus `Theme` (design tokens and Liquid Glass with macOS 14–15 fallbacks) and shared `Controls` |

```mermaid
flowchart LR
    PB[(NSPasteboard)] --> CM[ClipboardMonitor]
    CM --> SD{SecretDetector}
    SD -->|allowed| AM[AppModel]
    AM <--> HP[(history.json<br/>HistoryPersistence)]
    AM <--> PR[(Preferences<br/>UserDefaults)]
    HK[HotKeyCenter ⇧⌘V] --> SB[StatusBarController]
    SB --> MV[MainView + SwiftUI views]
    MV <--> AM
```

On macOS 26 the UI uses Liquid Glass (`glassEffect`, `GlassEffectContainer`, `.glass` button
styles). On macOS 14–15 it falls back to materials with hairline borders. It respects Reduce
Transparency, Reduce Motion and Increase Contrast.

## Localization

The app ships in English, Bengali (বাংলা), Spanish, French and German.

- `ClipboardTool/Localizable.xcstrings`: the string catalog Xcode builds from.
- `Support/Localizations/<lang>.lproj/Localizable.strings`: the same strings for `install.sh`
  builds without Xcode.

Keep both in sync. Every key needs a translation in all five languages.


## Troubleshooting

- **No menu bar icon.** The notch or a menu bar manager may be hiding it. Press **⇧⌘V**, or open
  the app again from Applications.
- **⇧⌘V does nothing.** Another app may already use it. Record a different shortcut in the
  **Shortcuts** tab.
- **Nothing gets saved.** Check that the switch at the top is on. Then check that Clipboard Tool
  is allowed under **System Settings › Privacy & Security › Paste from Other Apps**.
- **A copied password didn't show up.** That's on purpose. Turn off **Skip passwords** in
  Settings › General if you need it.
- **The Xcode build failed.** See `build/xcodebuild.log`. `install.sh` then retries with the Swift
  compiler automatically.
- **Recreating the demo video.** Run `./scripts/make_demo.sh`. It needs Screen Recording and
  Accessibility permission for your terminal app. Your real history is backed up and restored.


Questions or feedback: <alfezafarzine@gmail.com>
