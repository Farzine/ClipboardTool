import AppKit
import ServiceManagement

/// "Launch at login" through SMAppService (allowed for sandboxed App Store apps; off until the user turns it on).
enum LaunchAtLogin {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}

/// Starts a fresh copy of the app and quits this one (used after changing the language).
@MainActor
enum AppRelauncher {
    static func relaunch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, _ in
            Task { @MainActor in
                NSApp.terminate(nil)
            }
        }
    }
}

/// Short labels for the time badge, e.g. "42M AGO".
enum RelativeTime {
    static func badge(for date: Date, now: Date) -> String {
        let minutes = Int(max(0, now.timeIntervalSince(date)) / 60)
        let text: String
        if minutes < 1 {
            text = String(localized: "Just now")
        } else if minutes < 60 {
            text = String(localized: "\(minutes)m ago")
        } else if minutes < 1_440 {
            text = String(localized: "\(minutes / 60)h ago")
        } else if minutes < 10_080 {
            text = String(localized: "\(minutes / 1_440)d ago")
        } else if minutes < 43_200 {
            text = String(localized: "\(minutes / 10_080)w ago")
        } else if minutes < 525_600 {
            text = String(localized: "\(minutes / 43_200)mo ago")
        } else {
            text = String(localized: "\(minutes / 525_600)y ago")
        }
        return text.uppercased()
    }
}
