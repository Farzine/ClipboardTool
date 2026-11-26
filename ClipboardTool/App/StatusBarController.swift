import AppKit
import Carbon.HIToolbox
import Combine
import SwiftUI
import UniformTypeIdentifiers

/// Owns the menu bar item and the popover that shows the history.
@MainActor
final class StatusBarController: NSObject, NSPopoverDelegate, PopoverHost {
    private let model: AppModel
    private let prefs: Preferences
    private let statusItem: NSStatusItem
    private let popover = NSPopover()
    private var keyMonitor: Any?
    private var cancellables: Set<AnyCancellable> = []
    /// When the popover closes, hide the app so focus returns to the app the user was in.
    private var hideAppOnClose = true

    private static let digitKeyCodes = [
        kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5,
        kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9,
    ]

    init(model: AppModel, prefs: Preferences) {
        self.model = model
        self.prefs = prefs
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        model.host = self
        configureStatusItem()
        configurePopover()
        observeChanges()
    }

    // MARK: - Setup

    private func configureStatusItem() {
        statusItem.autosaveName = "ClipboardToolStatusItem"
        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(statusItemClicked(_:))
        _ = button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.toolTip = AppInfo.name
        updateStatusItem()
    }

    private func configurePopover() {
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        let hosting = NSHostingController(rootView: MainView(model: model, prefs: prefs))
        popover.contentViewController = hosting
        popover.contentSize = NSSize(width: MainView.width, height: MainView.height)
        applyAppearance()
    }

    private func observeChanges() {
        // receive(on:) delivers after the property has actually changed.
        model.$items
            .map { $0.count }
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                MainActor.assumeIsolated { self.updateStatusItem() }
            }
            .store(in: &cancellables)

        prefs.$showCountOnIcon
            .combineLatest(prefs.$captureEnabled)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                MainActor.assumeIsolated { self.updateStatusItem() }
            }
            .store(in: &cancellables)

        prefs.$appearance
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                MainActor.assumeIsolated { self.applyAppearance() }
            }
            .store(in: &cancellables)

        prefs.$hotKey
            .removeDuplicates()
            .sink { combo in
                MainActor.assumeIsolated { HotKeyCenter.shared.apply(combo) }
            }
            .store(in: &cancellables)

        model.$isRecordingShortcut
            .removeDuplicates()
            .sink { recording in
                MainActor.assumeIsolated {
                    if recording { HotKeyCenter.shared.suspend() } else { HotKeyCenter.shared.resume() }
                }
            }
            .store(in: &cancellables)
    }

    private func updateStatusItem() {
        guard let button = statusItem.button else { return }
        let image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: AppInfo.name)
        image?.isTemplate = true
        button.image = image
        if prefs.showCountOnIcon {
            button.title = " " + Self.compactCount(model.items.count)
            button.imagePosition = .imageLeading
            button.font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        } else {
            button.title = ""
            button.imagePosition = .imageOnly
        }
        button.appearsDisabled = !prefs.captureEnabled
    }

    static func compactCount(_ count: Int) -> String {
        if count < 1_000 { return String(count) }
        if count < 10_000 {
            let tenths = (count + 50) / 100 // round to one decimal
            return tenths % 10 == 0 ? "\(tenths / 10)k" : "\(tenths / 10).\(tenths % 10)k"
        }
        return "\(count / 1_000)k"
    }

    private func applyAppearance() {
        let appearance = prefs.appearance.nsAppearance
        NSApp.appearance = appearance
        popover.appearance = appearance
    }

    // MARK: - Status item clicks

    @objc private func statusItemClicked(_ sender: Any?) {
        let event = NSApp.currentEvent
        let isRightClick = event?.type == .rightMouseUp
        let isControlClick = event?.modifierFlags.contains(.control) ?? false
        if isRightClick || isControlClick {
            showContextMenu()
        } else {
            togglePopover()
        }
    }

    private func showContextMenu() {
        if popover.isShown { closePopover() }
        let menu = NSMenu()

        let open = NSMenuItem(title: String(localized: "Open Clipboard Tool"), action: #selector(openFromMenu), keyEquivalent: "")
        open.target = self
        menu.addItem(open)

        let pauseTitle = prefs.captureEnabled ? String(localized: "Pause Capturing") : String(localized: "Resume Capturing")
        let pause = NSMenuItem(title: pauseTitle, action: #selector(toggleCapture), keyEquivalent: "")
        pause.target = self
        menu.addItem(pause)

        menu.addItem(.separator())

        let settings = NSMenuItem(title: String(localized: "Settings…"), action: #selector(openSettingsFromMenu), keyEquivalent: "")
        settings.target = self
        menu.addItem(settings)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: String(localized: "Quit Clipboard Tool"), action: #selector(quitApp), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func openFromMenu() {
        showPopover()
    }

    @objc private func toggleCapture() {
        prefs.captureEnabled.toggle()
    }

    @objc private func openSettingsFromMenu() {
        showPopover()
        model.showSettings = true
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    // MARK: - Popover

    func togglePopover() {
        if popover.isShown {
            closePopover()
        } else {
            showPopover()
        }
    }

    func showPopover(resetState: Bool = true) {
        guard let button = statusItem.button else { return }
        if resetState { model.prepareForShow() }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        installKeyMonitor()
    }

    func closePopover() {
        hideAppOnClose = true
        popover.performClose(nil)
    }

    private func closePopoverKeepingFocus() {
        hideAppOnClose = false
        popover.performClose(nil)
    }

    func popoverDidClose(_ notification: Notification) {
        removeKeyMonitor()
        model.isRecordingShortcut = false
        if hideAppOnClose { NSApp.hide(nil) }
        hideAppOnClose = true
    }

    // MARK: - Keyboard

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let keyCode = Int(event.keyCode)
            let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
            let handled = MainActor.assumeIsolated {
                self?.handleKey(keyCode: keyCode, modifiers: modifiers) ?? false
            }
            return handled ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    /// Returns true when the key was used and should not reach the focused view.
    private func handleKey(keyCode: Int, modifiers: NSEvent.ModifierFlags) -> Bool {
        guard popover.isShown, !model.isRecordingShortcut else { return false }
        let noModifiers = modifiers.isEmpty
        let commandOnly = modifiers == .command
        let isReturn = keyCode == kVK_Return || keyCode == kVK_ANSI_KeypadEnter

        if model.editor != nil {
            if keyCode == kVK_Escape { model.cancelEditor(); return true }
            if isReturn && commandOnly { model.commitEditor(); return true }
            return false
        }
        if model.showSettings {
            if keyCode == kVK_Escape { model.showSettings = false; return true }
            return false
        }

        if keyCode == kVK_Escape && noModifiers {
            if model.searchText.isEmpty { closePopover() } else { model.searchText = "" }
            return true
        }
        if commandOnly && keyCode == kVK_ANSI_W { closePopover(); return true }
        if commandOnly && keyCode == kVK_ANSI_Comma { model.showSettings = true; return true }
        if commandOnly && keyCode == kVK_ANSI_F {
            if model.tab == .shortcuts { model.tab = .all }
            model.requestSearchFocus()
            return true
        }

        guard model.tab != .shortcuts else { return false }

        if noModifiers && keyCode == kVK_DownArrow { model.moveHighlight(1); return true }
        if noModifiers && keyCode == kVK_UpArrow { model.moveHighlight(-1); return true }
        if noModifiers && isReturn { model.copyHighlighted(); return true }
        if commandOnly && keyCode == kVK_Delete { model.deleteHighlighted(); return true }
        if commandOnly && keyCode == kVK_ANSI_D { model.toggleFavoriteHighlighted(); return true }
        if commandOnly && keyCode == kVK_ANSI_E { model.editHighlighted(); return true }
        if commandOnly, let index = Self.digitKeyCodes.firstIndex(of: keyCode) {
            model.copyVisible(at: index)
            return true
        }
        return false
    }

    // MARK: - Import / export (PopoverHost)

    func runExport() {
        let panel = NSSavePanel()
        panel.title = String(localized: "Export History")
        panel.nameFieldStringValue = "Clipboard Tool History.json"
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        present(panel) { [weak self] url in
            guard let self else { return }
            do {
                let data = try self.model.exportData()
                try data.write(to: url, options: [.atomic])
                self.model.showToast(String(localized: "History exported"))
            } catch {
                self.model.showToast(error.localizedDescription)
            }
        }
    }

    func runImport() {
        let panel = NSOpenPanel()
        panel.title = String(localized: "Import History")
        panel.allowedContentTypes = [.json, .plainText]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        present(panel) { [weak self] url in
            guard let self else { return }
            do {
                let data = try Data(contentsOf: url)
                let added = try self.model.importData(data)
                self.model.showSettings = false
                self.model.showToast(String(localized: "New items imported: \(added)"))
            } catch {
                self.model.showToast(error.localizedDescription)
            }
        }
    }

    /// Open and save panels can't sit on top of a popover, so close it, run the panel, then reopen.
    private func present(_ panel: NSSavePanel, completion: (URL) -> Void) {
        closePopoverKeepingFocus()
        NSApp.activate(ignoringOtherApps: true)
        let response = panel.runModal()
        if response == .OK, let url = panel.url {
            completion(url)
        }
        showPopover(resetState: false)
    }
}
