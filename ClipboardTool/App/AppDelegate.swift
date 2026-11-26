import AppKit

/// Entry point. Clipboard Tool is a menu bar app (LSUIElement), so there is no Dock icon or main window.
@main
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var prefs: Preferences?
    private var model: AppModel?
    private var statusBar: StatusBarController?

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) {
            app.run()
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        installMainMenu()

        let prefs = Preferences()
        let model = AppModel(prefs: prefs)
        let statusBar = StatusBarController(model: model, prefs: prefs)
        self.prefs = prefs
        self.model = model
        self.statusBar = statusBar

        HotKeyCenter.shared.onPress = { [weak statusBar] in
            statusBar?.togglePopover()
        }
        model.start()

        if !prefs.hasLaunchedBefore {
            prefs.hasLaunchedBefore = true
            // Show the window once so new users can see where the app lives.
            Task { @MainActor [weak statusBar] in
                try? await Task.sleep(for: .milliseconds(700))
                statusBar?.showPopover()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        model?.saveNow(synchronously: true)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // Opening the app again from Finder or Spotlight shows the history.
        statusBar?.showPopover()
        return false
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    /// Menu bar apps have no visible menu, but text fields still need the Edit menu's
    /// key equivalents (⌘C, ⌘V, ⌘X, ⌘A, ⌘Z) to work.
    private func installMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit \(AppInfo.name)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        NSApp.mainMenu = mainMenu
    }
}
