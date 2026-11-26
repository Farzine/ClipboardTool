# Submitting Clipboard Tool to the Mac App Store

Already done in the project:

- App Sandbox enabled (required for the Mac App Store). Only extra permission: read/write files the user picks, for import/export.
- Hardened Runtime, `LSApplicationCategoryType` = Productivity, `ITSAppUsesNonExemptEncryption` = NO (no export-compliance questions)
- Privacy manifest (`PrivacyInfo.xcprivacy`): no tracking, no data collected, UserDefaults reason `CA92.1`
- App icon at every macOS size, 5 languages, minimum macOS 14
- Launch at login is **off by default** and only turns on when the user asks (Guideline 2.4.5)
- No private APIs, and no Accessibility permission needed. The global shortcut uses the public Carbon hot key API, which works in the sandbox.

---

## Step 1: Apple Developer account

Enroll at <https://developer.apple.com/programs/> as an individual or as Kite Games Studio
(an organization needs a D-U-N-S number). Approval usually takes 1–2 days.

## Step 2: Fill in the two constants

In `ClipboardTool/App/AppInfo.swift`:

```swift
static let supportEmail = "support@kitegamesstudio.com"   // a real inbox you read
static let appStoreID = ""                                  // fill in after Step 4 (optional)
```

`appStoreID` is the number shown under **App Store Connect › your app › App Information › Apple ID**.
Once it's set, "Rate us" opens your App Store review page.

## Step 3: Signing in Xcode

1. Open `ClipboardTool.xcodeproj` (Xcode 16 or later).
2. Select the **ClipboardTool** target, then the **Signing & Capabilities** tab.
3. Leave **Automatically manage signing** checked and choose your **Team**.
4. Xcode registers the bundle ID `com.kitegamesstudio.clipboardtool` for you. If you want a
   different one, change it here and use the same one in Step 4.
5. Press **⌘R** once to check that it runs.

## Step 4: Create the app in App Store Connect

<https://appstoreconnect.apple.com> › **Apps** › **+** › **New App**

| Field | Value |
|---|---|
| Platform | macOS |
| Name | Clipboard Tool *(if it's taken, try "Clipboard Tool – History" or "Clipboard Tool: Copy History")* |
| Primary language | English (U.S.) |
| Bundle ID | com.kitegamesstudio.clipboardtool |
| SKU | clipboardtool-mac-001 |
| User access | Full access |

## Step 5: Upload a build

1. In Xcode's toolbar, set the run destination to **My Mac**.
2. Choose **Product › Archive**. When it finishes, the Organizer window opens.
3. Click **Distribute App › App Store Connect › Distribute**. Keep the defaults.
4. After 5–30 minutes the build appears in App Store Connect under **TestFlight** and on the
   version page.

For each new upload, raise **Build** (`CURRENT_PROJECT_VERSION`) in the target's General tab.
For a new public release, also raise **Version** (`MARKETING_VERSION`).

## Step 6: Store listing (copy-paste ready)

**Subtitle** (30 characters max)
> Clipboard history, organized

**Promotional text**
> Everything you copy, one shortcut away. Search, star and reuse your clipboard history, right from the menu bar.

**Description**
> Clipboard Tool keeps a history of the text you copy, so you can find it again and paste it anywhere.
>
> Press ⇧⌘V (or click the menu bar icon) to see everything you've copied, newest first. Click an item to copy it again, then paste with ⌘V.
>
> FEATURES
> • Instant search across your whole history
> • Favorites that are never deleted automatically
> • Edit items, or add your own snippets
> • Select several items to copy them together, merge them or delete them
> • Keyboard friendly: arrow keys, Return, ⌘1–⌘9
> • A history limit and automatic cleanup of old items
> • Import and export your history as a file
> • Light and dark themes, available in English, Bengali, Spanish, French and German
>
> PRIVATE BY DESIGN
> • Your history never leaves your Mac. No accounts, no cloud, no analytics.
> • Copies from password managers are never saved.
> • Text that looks like a password, API key or token is skipped automatically.
> • Pause capturing at any time with one click.

**Keywords** (100 characters max)
> clipboard,history,copy,paste,manager,snippets,menu bar,favorites,productivity,text

**Support URL**: a page with your contact email (it can be a simple page on your site).
**Privacy Policy URL**: host `PRIVACY.md` (for example as a web page or a public GitHub file) and paste the link.
**Category**: Productivity (secondary: Utilities)
**Copyright**: 2026 Kite Games Studio
**Price**: your choice (Free is simplest)

**Age rating**: answer *None* to every question, which gives 4+.

**App Privacy** › Get Started › "Do you or your third-party partners collect data from this app?" › **No**
(the app shows *Data Not Collected*).

## Step 7: Screenshots

At least 1 (up to 10), in a 16:10 size: **1280×800**, **1440×900**, **2560×1600** or **2880×1800**.

Easy way: set your display to a scaled resolution, open the popover over a clean wallpaper,
press **⇧⌘5**, and capture a 1440×900 area. Good shots: the history list, search results,
Favorites, Settings and the Shortcuts tab. Fill the history with realistic, non-personal
sample text first. Don't use real emails or names.

## Step 8: Notes for App Review

Paste this into **App Review Information › Notes**:

> Clipboard Tool is a clipboard history manager that runs in the menu bar (LSUIElement, no Dock icon).
>
> How to test:
> 1. Launch the app. Its window opens from the menu bar clipboard icon (also opened with ⇧⌘V).
> 2. Copy some text in any app (for example TextEdit). It appears at the top of the list.
> 3. Click any item to copy it back to the clipboard, then paste with ⌘V.
> 4. Settings (gear icon) has storage limits, import/export, language and theme.
>
> Reading the clipboard is the app's core function. The app watches the clipboard's change counter and reads only plain text. Items marked as concealed or transient by password managers (nspasteboard.org conventions) are never read. Everything is stored locally inside the app's sandbox container. Nothing is sent over the network, and the app has no network entitlement.
> The global shortcut uses RegisterEventHotKey and needs no Accessibility permission. Launch at login uses SMAppService and is off until the user turns it on.
> No account or sign-in is required.

Sign-in required: **No**. Contact info: your name, phone and email.

## Step 8b: Check before you submit

- [ ] `supportEmail` set to a real address
- [ ] Privacy policy URL works
- [ ] App runs from the Archive build (install it from **Organizer › Distribute › Copy App** and try it)
- [ ] Screenshots don't show personal data
- [ ] Version and build numbers raised for each upload

## Step 9: Submit

On the version page, choose the build, then **Add for Review › Submit to App Review**.
First reviews usually take 1–3 days. If App Review asks a question, answer in Resolution Center
with the notes above.

### If App Review pushes back

| Feedback | What to reply / change |
|---|---|
| 5.1.1: why do you read the pasteboard? | Clipboard history is the app's only purpose. It's local only, password managers are excluded, and capturing can be paused. |
| 2.4.5: starts automatically | It doesn't. Launch at login is opt-in through SMAppService. |
| 4.2: minimum functionality | Point to search, favorites, editing, merging, import/export and keyboard control. |
| Name already in use | Change the App Store name in App Store Connect only. The app's bundle name can stay "Clipboard Tool". |
