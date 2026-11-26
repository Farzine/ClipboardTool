import Carbon.HIToolbox
import Foundation

/// Registers the global "open Clipboard Tool" shortcut with the Carbon hot key API.
/// RegisterEventHotKey works inside the App Sandbox and needs no Accessibility permission.
@MainActor
final class HotKeyCenter {
    static let shared = HotKeyCenter()

    /// Called on the main thread when the shortcut is pressed.
    var onPress: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var handlerInstalled = false
    private var combo: HotKeyCombo?
    private var suspended = false
    private var retryTask: Task<Void, Never>?

    private init() {}

    /// Sets (or clears, with nil) the shortcut.
    func apply(_ newCombo: HotKeyCombo?) {
        combo = newCombo
        if !suspended { register() }
    }

    /// Temporarily turns the shortcut off, e.g. while the user records a new one.
    func suspend() {
        suspended = true
        unregister()
    }

    func resume() {
        guard suspended else { return }
        suspended = false
        register()
    }

    fileprivate func handlePress() {
        onPress?()
    }

    private func register() {
        unregister()
        retryTask?.cancel()
        guard let combo else { return }
        installHandlerIfNeeded()

        var ref: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: OSType(0x434C_5054), id: 1) // "CLPT"
        let status = RegisterEventHotKey(combo.keyCode, combo.carbonModifiers, hotKeyID, GetApplicationEventTarget(), 0, &ref)
        if status == 0 {
            hotKeyRef = ref
        } else {
            // Another copy of the app may still be quitting (e.g. after a language change). Try again shortly.
            retryTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled, let self, !self.suspended, self.hotKeyRef == nil else { return }
                var retryRef: EventHotKeyRef?
                if RegisterEventHotKey(combo.keyCode, combo.carbonModifiers, hotKeyID, GetApplicationEventTarget(), 0, &retryRef) == 0 {
                    self.hotKeyRef = retryRef
                }
            }
        }
    }

    private func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        hotKeyRef = nil
    }

    private func installHandlerIfNeeded() {
        guard !handlerInstalled else { return }
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), hotKeyEventHandler, 1, &eventType, nil, nil)
        handlerInstalled = (status == 0)
    }
}

/// Carbon callback. Must be a plain C-compatible function, so it hops to the main actor explicitly.
private func hotKeyEventHandler(_ callRef: EventHandlerCallRef?, _ event: EventRef?, _ userData: UnsafeMutableRawPointer?) -> OSStatus {
    DispatchQueue.main.async {
        MainActor.assumeIsolated {
            HotKeyCenter.shared.handlePress()
        }
    }
    return 0
}
