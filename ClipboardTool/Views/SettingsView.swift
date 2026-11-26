import AppKit
import SwiftUI

/// Settings card with General / Storage / Language tabs.
struct SettingsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var prefs: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Settings")
                    .font(.system(size: 20, weight: .bold))
                Spacer()
                CloseButton {
                    model.showSettings = false
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)
            .padding(.bottom, 10)

            SettingsTabBar(selection: $model.settingsTab)
                .padding(.horizontal, 24)

            ScrollView {
                Group {
                    switch model.settingsTab {
                    case .general:
                        GeneralSettingsView(model: model, prefs: prefs)
                    case .storage:
                        StorageSettingsView(model: model, prefs: prefs)
                    case .language:
                        LanguageSettingsView(model: model, prefs: prefs)
                    }
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 12)
            }
        }
        .frame(width: 580, height: 530)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.cardFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.border)
        )
        .shadow(color: Color.black.opacity(0.3), radius: 24, y: 8)
    }
}

struct SettingsTabBar: View {
    @Binding var selection: SettingsTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(SettingsTab.allCases) { tab in
                Button {
                    selection = tab
                } label: {
                    Label(tab.title, systemImage: tab.systemImage)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(selection == tab ? Color.primary : Color.secondary)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(selection == tab ? Theme.accent : Color.clear)
                                .frame(height: 2)
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .background(alignment: .bottom) {
            Rectangle()
                .fill(Theme.border)
                .frame(height: 1)
        }
    }
}

// MARK: - Rows

struct SettingRow<Accessory: View>: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    @ViewBuilder let accessory: () -> Accessory

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 14.5, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Color.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            accessory()
        }
        .padding(.vertical, 14)
    }
}

struct SettingToggleRow: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    @Binding var isOn: Bool

    var body: some View {
        SettingRow(title: title, subtitle: subtitle) {
            Toggle(title, isOn: $isOn)
                .toggleStyle(.switch)
                .labelsHidden()
        }
    }
}

struct NumberField: View {
    let placeholder: String
    @Binding var text: String
    let isEnabled: Bool

    var body: some View {
        TextField(placeholder, text: $text)
            .textFieldStyle(.plain)
            .font(.system(size: 14))
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Theme.fieldFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(Theme.border)
            )
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1 : 0.5)
            .onChange(of: text) { _, newValue in
                let cleaned = String(newValue.filter { $0.isASCII && $0.isNumber }.prefix(7))
                if cleaned != newValue { text = cleaned }
            }
    }
}

// MARK: - General

struct GeneralSettingsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var prefs: Preferences
    @State var launchAtLogin = LaunchAtLogin.isEnabled
    @State var launchError: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingToggleRow(
                title: "Item count on the icon",
                subtitle: "Show how many items are in the history next to the menu bar icon.",
                isOn: $prefs.showCountOnIcon
            )
            Divider()
            SettingToggleRow(
                title: "Empty items",
                subtitle: "Save copies that contain only spaces or nothing.",
                isOn: $prefs.saveEmptyItems
            )
            Divider()
            SettingToggleRow(
                title: "Skip passwords",
                subtitle: "Don't save copied text that looks like a password or an access key.",
                isOn: $prefs.skipPasswords
            )
            Divider()
            SettingToggleRow(
                title: "Launch at login",
                subtitle: "Start Clipboard Tool automatically when you log in.",
                isOn: launchBinding
            )
            if let launchError {
                Text(launchError)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.destructive)
                    .padding(.bottom, 10)
            }
            Divider()
            SettingRow(title: "Theme", subtitle: "Light, dark or the same as your system.") {
                Picker("Theme", selection: $prefs.appearance) {
                    ForEach(AppearanceMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .labelsHidden()
                .frame(width: 170)
            }
            Divider()
            SettingRow(title: "Your data", subtitle: "Back up the history to a file or restore it.") {
                HStack(spacing: 8) {
                    Button {
                        model.host?.runImport()
                    } label: {
                        Label("Import", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(AccentButtonStyle(kind: .secondary))

                    Button {
                        model.host?.runExport()
                    } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(AccentButtonStyle())
                }
            }
            Divider()
            HStack {
                Text("Version \(AppInfo.version) (\(AppInfo.build))")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.secondary)
                Spacer()
                Button {
                    NSApp.terminate(nil)
                } label: {
                    Label("Quit Clipboard Tool", systemImage: "power")
                }
                .buttonStyle(AccentButtonStyle(kind: .secondary))
            }
            .padding(.vertical, 16)
        }
    }

    private var launchBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin },
            set: { newValue in
                do {
                    try LaunchAtLogin.setEnabled(newValue)
                    launchError = nil
                } catch {
                    launchError = error.localizedDescription
                }
                launchAtLogin = LaunchAtLogin.isEnabled
            }
        )
    }
}

// MARK: - Storage

struct StorageSettingsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var prefs: Preferences
    @State var limitEnabled = false
    @State var limitText = ""
    @State var ageEnabled = false
    @State var ageText = ""
    @State var ageUnit: AgeUnit = .days
    @State var loaded = false
    @State var confirmClear = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingRow(title: "History limit", subtitle: "The most items to keep. Favorites don't count.") {
                Toggle("History limit", isOn: $limitEnabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
            }
            NumberField(placeholder: String(Preferences.defaultHistoryLimit), text: $limitText, isEnabled: limitEnabled)

            SettingRow(title: "Delete old items", subtitle: "Automatically delete items older than:") {
                Toggle("Delete old items", isOn: $ageEnabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
            }
            .padding(.top, 10)
            HStack(spacing: 12) {
                NumberField(placeholder: String(Preferences.defaultDeleteOldAmount), text: $ageText, isEnabled: ageEnabled)
                Picker("Unit", selection: $ageUnit) {
                    ForEach(AgeUnit.allCases) { unit in
                        Text(unit.title).tag(unit)
                    }
                }
                .labelsHidden()
                .disabled(!ageEnabled)
                .frame(maxWidth: .infinity)
            }

            if let warning = removalWarning {
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.orange)
                    .padding(.top, 12)
            }

            HStack(spacing: 10) {
                Spacer()
                Button("Reset") { load() }
                    .buttonStyle(AccentButtonStyle(kind: .secondary))
                    .disabled(!isDirty)
                Button("Save") { save() }
                    .buttonStyle(AccentButtonStyle())
                    .disabled(!isDirty || !isValid)
            }
            .padding(.top, 18)

            Divider()
                .padding(.vertical, 18)

            SettingRow(title: "Clear history", subtitle: "Delete every item except favorites. You can undo right after.") {
                if confirmClear {
                    HStack(spacing: 8) {
                        Button("Cancel") { confirmClear = false }
                            .buttonStyle(AccentButtonStyle(kind: .secondary))
                        Button("Delete") {
                            confirmClear = false
                            model.clearHistory()
                        }
                        .buttonStyle(AccentButtonStyle(kind: .destructive))
                    }
                } else {
                    Button("Clear…") { confirmClear = true }
                        .buttonStyle(AccentButtonStyle(kind: .secondary))
                        .disabled(model.items.allSatisfy { $0.isFavorite })
                }
            }
            Text("Items in history: \(model.items.count)")
                .font(.system(size: 12))
                .foregroundStyle(Color.secondary)
                .padding(.bottom, 12)
        }
        .onAppear {
            if !loaded {
                load()
                loaded = true
            }
        }
    }

    private func number(_ text: String) -> Int? {
        Int(text.trimmingCharacters(in: .whitespaces))
    }

    private var isValid: Bool {
        let limitOK = !limitEnabled || (number(limitText) ?? 0) >= 1
        let ageOK = !ageEnabled || (number(ageText) ?? 0) >= 1
        return limitOK && ageOK
    }

    private var isDirty: Bool {
        let limitChanged: Bool = limitEnabled != prefs.historyLimitEnabled || number(limitText) != Optional(prefs.historyLimit)
        let ageChanged: Bool = ageEnabled != prefs.deleteOldEnabled || number(ageText) != Optional(prefs.deleteOldAmount)
        let unitChanged: Bool = ageUnit != prefs.deleteOldUnit
        return limitChanged || ageChanged || unitChanged
    }

    private var removalWarning: String? {
        guard isDirty, isValid else { return nil }
        let limit: Int? = limitEnabled ? number(limitText) : nil
        let maxAge: TimeInterval? = ageEnabled ? TimeInterval(number(ageText) ?? 0) * ageUnit.seconds : nil
        let count = model.retentionVictims(limit: limit, maxAge: maxAge).count
        guard count > 0 else { return nil }
        return String(localized: "Items deleted when you save: \(count)")
    }

    private func load() {
        limitEnabled = prefs.historyLimitEnabled
        limitText = String(prefs.historyLimit)
        ageEnabled = prefs.deleteOldEnabled
        ageText = String(prefs.deleteOldAmount)
        ageUnit = prefs.deleteOldUnit
    }

    private func save() {
        guard isValid else { return }
        prefs.historyLimitEnabled = limitEnabled
        if let value = number(limitText), value >= 1 { prefs.historyLimit = value }
        prefs.deleteOldEnabled = ageEnabled
        if let value = number(ageText), value >= 1 { prefs.deleteOldAmount = value }
        prefs.deleteOldUnit = ageUnit
        load()
        model.applyRetention()
        model.showToast(String(localized: "Storage settings saved"))
    }
}

// MARK: - Language

struct LanguageSettingsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var prefs: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Choose the language Clipboard Tool uses.")
                .font(.system(size: 12.5))
                .foregroundStyle(Color.secondary)
                .padding(.vertical, 14)

            LanguageOptionRow(
                title: Text("System default"),
                subtitle: nil,
                isSelected: prefs.languageOverride.isEmpty
            ) {
                prefs.languageOverride = ""
            }
            ForEach(AppLanguage.supported) { language in
                Divider()
                LanguageOptionRow(
                    title: Text(verbatim: language.nativeName),
                    subtitle: Locale.current.localizedString(forLanguageCode: language.code),
                    isSelected: prefs.languageOverride == language.code
                ) {
                    prefs.languageOverride = language.code
                }
            }

            if prefs.languageOverride != prefs.languageOverrideAtLaunch {
                HStack(spacing: 12) {
                    Image(systemName: "arrow.clockwise.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Theme.accent)
                    Text("Restart Clipboard Tool to use the new language.")
                        .font(.system(size: 13))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("Restart now") {
                        model.saveNow(synchronously: true)
                        AppRelauncher.relaunch()
                    }
                    .buttonStyle(AccentButtonStyle())
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Theme.accent.opacity(0.1))
                )
                .padding(.top, 14)
            }
        }
        .padding(.bottom, 12)
    }
}

struct LanguageOptionRow: View {
    let title: Text
    let subtitle: String?
    let isSelected: Bool
    let action: () -> Void
    @State var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17))
                    .foregroundStyle(isSelected ? Theme.accent : Color.secondary)
                title
                    .font(.system(size: 14, weight: .medium))
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 6)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(hovering ? Theme.hoverFill : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
