import AppKit
import Carbon.HIToolbox
import SwiftUI

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

enum AgeUnit: String, CaseIterable, Identifiable {
    case hours, days, weeks, months

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .hours: return "Hours"
        case .days: return "Days"
        case .weeks: return "Weeks"
        case .months: return "Months"
        }
    }

    var seconds: TimeInterval {
        switch self {
        case .hours: return 3_600
        case .days: return 86_400
        case .weeks: return 604_800
        case .months: return 2_592_000 // 30 days
        }
    }
}

struct AppLanguage: Identifiable, Hashable {
    let code: String
    let nativeName: String
    var id: String { code }

    /// Languages the app ships translations for. Names are shown in their own language.
    static let supported: [AppLanguage] = [
        AppLanguage(code: "en", nativeName: "English"),
        AppLanguage(code: "bn", nativeName: "বাংলা"),
        AppLanguage(code: "es", nativeName: "Español"),
        AppLanguage(code: "fr", nativeName: "Français"),
        AppLanguage(code: "de", nativeName: "Deutsch"),
    ]
}

/// A global keyboard shortcut, stored in Carbon terms so it can be registered with RegisterEventHotKey.
struct HotKeyCombo: Codable, Equatable {
    var keyCode: UInt32
    var carbonModifiers: UInt32
    var keyLabel: String

    static let defaultCombo = HotKeyCombo(
        keyCode: UInt32(kVK_ANSI_V),
        carbonModifiers: UInt32(cmdKey | shiftKey),
        keyLabel: "V"
    )

    var displayString: String {
        var symbols = ""
        if carbonModifiers & UInt32(controlKey) != 0 { symbols += "⌃" }
        if carbonModifiers & UInt32(optionKey) != 0 { symbols += "⌥" }
        if carbonModifiers & UInt32(shiftKey) != 0 { symbols += "⇧" }
        if carbonModifiers & UInt32(cmdKey) != 0 { symbols += "⌘" }
        return symbols + keyLabel
    }

    static func carbonFlags(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var result: UInt32 = 0
        if flags.contains(.command) { result |= UInt32(cmdKey) }
        if flags.contains(.shift) { result |= UInt32(shiftKey) }
        if flags.contains(.option) { result |= UInt32(optionKey) }
        if flags.contains(.control) { result |= UInt32(controlKey) }
        return result
    }

    static func label(keyCode: UInt16, characters: String?) -> String {
        switch Int(keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Delete: return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_Home: return "↖"
        case kVK_End: return "↘"
        case kVK_PageUp: return "⇞"
        case kVK_PageDown: return "⇟"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        default:
            let trimmed = (characters ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "#\(keyCode)" : trimmed.uppercased()
        }
    }
}

/// User settings, persisted in UserDefaults.
@MainActor
final class Preferences: ObservableObject {
    private enum Keys {
        static let captureEnabled = "captureEnabled"
        static let showCountOnIcon = "showCountOnIcon"
        static let saveEmptyItems = "saveEmptyItems"
        static let skipPasswords = "skipPasswords"
        static let appearance = "appearance"
        static let historyLimitEnabled = "historyLimitEnabled"
        static let historyLimit = "historyLimit"
        static let deleteOldEnabled = "deleteOldEnabled"
        static let deleteOldAmount = "deleteOldAmount"
        static let deleteOldUnit = "deleteOldUnit"
        static let hotKey = "hotKey"
        static let hotKeyDisabled = "hotKeyDisabled"
        static let languageOverride = "languageOverride"
        static let hasLaunchedBefore = "hasLaunchedBefore"
    }

    static let defaultHistoryLimit = 1000
    static let defaultDeleteOldAmount = 30

    private let defaults: UserDefaults

    @Published var captureEnabled: Bool { didSet { defaults.set(captureEnabled, forKey: Keys.captureEnabled) } }
    @Published var showCountOnIcon: Bool { didSet { defaults.set(showCountOnIcon, forKey: Keys.showCountOnIcon) } }
    @Published var saveEmptyItems: Bool { didSet { defaults.set(saveEmptyItems, forKey: Keys.saveEmptyItems) } }
    @Published var skipPasswords: Bool { didSet { defaults.set(skipPasswords, forKey: Keys.skipPasswords) } }
    @Published var appearance: AppearanceMode { didSet { defaults.set(appearance.rawValue, forKey: Keys.appearance) } }
    @Published var historyLimitEnabled: Bool { didSet { defaults.set(historyLimitEnabled, forKey: Keys.historyLimitEnabled) } }
    @Published var historyLimit: Int { didSet { defaults.set(historyLimit, forKey: Keys.historyLimit) } }
    @Published var deleteOldEnabled: Bool { didSet { defaults.set(deleteOldEnabled, forKey: Keys.deleteOldEnabled) } }
    @Published var deleteOldAmount: Int { didSet { defaults.set(deleteOldAmount, forKey: Keys.deleteOldAmount) } }
    @Published var deleteOldUnit: AgeUnit { didSet { defaults.set(deleteOldUnit.rawValue, forKey: Keys.deleteOldUnit) } }
    @Published var hasLaunchedBefore: Bool { didSet { defaults.set(hasLaunchedBefore, forKey: Keys.hasLaunchedBefore) } }

    /// nil means the global shortcut is turned off.
    @Published var hotKey: HotKeyCombo? {
        didSet {
            if let hotKey, let data = try? JSONEncoder().encode(hotKey) {
                defaults.set(data, forKey: Keys.hotKey)
                defaults.set(false, forKey: Keys.hotKeyDisabled)
            } else {
                defaults.removeObject(forKey: Keys.hotKey)
                defaults.set(true, forKey: Keys.hotKeyDisabled)
            }
        }
    }

    /// Empty string = follow the system language.
    @Published var languageOverride: String {
        didSet {
            defaults.set(languageOverride, forKey: Keys.languageOverride)
            if languageOverride.isEmpty {
                defaults.removeObject(forKey: "AppleLanguages")
            } else {
                defaults.set([languageOverride], forKey: "AppleLanguages")
            }
        }
    }

    /// The language setting the app was launched with (a change needs a restart).
    let languageOverrideAtLaunch: String

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Keys.captureEnabled: true,
            Keys.showCountOnIcon: true,
            Keys.saveEmptyItems: false,
            Keys.skipPasswords: true,
            Keys.appearance: AppearanceMode.system.rawValue,
            Keys.historyLimitEnabled: false,
            Keys.historyLimit: Preferences.defaultHistoryLimit,
            Keys.deleteOldEnabled: false,
            Keys.deleteOldAmount: Preferences.defaultDeleteOldAmount,
            Keys.deleteOldUnit: AgeUnit.days.rawValue,
            Keys.hotKeyDisabled: false,
            Keys.languageOverride: "",
            Keys.hasLaunchedBefore: false,
        ])

        captureEnabled = defaults.bool(forKey: Keys.captureEnabled)
        showCountOnIcon = defaults.bool(forKey: Keys.showCountOnIcon)
        saveEmptyItems = defaults.bool(forKey: Keys.saveEmptyItems)
        skipPasswords = defaults.bool(forKey: Keys.skipPasswords)
        appearance = AppearanceMode(rawValue: defaults.string(forKey: Keys.appearance) ?? "") ?? .system
        historyLimitEnabled = defaults.bool(forKey: Keys.historyLimitEnabled)
        historyLimit = max(1, defaults.integer(forKey: Keys.historyLimit))
        deleteOldEnabled = defaults.bool(forKey: Keys.deleteOldEnabled)
        deleteOldAmount = max(1, defaults.integer(forKey: Keys.deleteOldAmount))
        deleteOldUnit = AgeUnit(rawValue: defaults.string(forKey: Keys.deleteOldUnit) ?? "") ?? .days
        hasLaunchedBefore = defaults.bool(forKey: Keys.hasLaunchedBefore)
        languageOverride = defaults.string(forKey: Keys.languageOverride) ?? ""

        if defaults.bool(forKey: Keys.hotKeyDisabled) {
            hotKey = nil
        } else if let data = defaults.data(forKey: Keys.hotKey),
                  let saved = try? JSONDecoder().decode(HotKeyCombo.self, from: data) {
            hotKey = saved
        } else {
            hotKey = HotKeyCombo.defaultCombo
        }

        languageOverrideAtLaunch = defaults.string(forKey: Keys.languageOverride) ?? ""
    }

    /// Maximum age for non-favorite items, or nil when "Delete old items" is off.
    var maxItemAge: TimeInterval? {
        deleteOldEnabled ? TimeInterval(deleteOldAmount) * deleteOldUnit.seconds : nil
    }

    /// Maximum number of non-favorite items, or nil when "History limit" is off.
    var effectiveHistoryLimit: Int? {
        historyLimitEnabled ? historyLimit : nil
    }
}
