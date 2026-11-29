import AppKit
import Carbon.HIToolbox
import SwiftUI

/// The "Shortcuts" tab: the global shortcut recorder and a list of in-window keys.
struct ShortcutsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var prefs: Preferences

    private struct Hint: Identifiable {
        let id: Int
        let keys: String
        let title: LocalizedStringKey
    }

    private var hints: [Hint] {
        [
            Hint(id: 0, keys: "↑ ↓", title: "Move between items"),
            Hint(id: 1, keys: "↩", title: "Copy the highlighted item and close"),
            Hint(id: 2, keys: "⌘1 … ⌘9", title: "Copy item 1 to 9 and close"),
            Hint(id: 3, keys: "⌘F", title: "Search"),
            Hint(id: 4, keys: "⌘D", title: "Add or remove from favorites"),
            Hint(id: 5, keys: "⌘E", title: "Edit the highlighted item"),
            Hint(id: 6, keys: "⌘⌫", title: "Delete the highlighted item"),
            Hint(id: 7, keys: "⌘,", title: "Open settings"),
            Hint(id: 8, keys: "Esc", title: "Clear the search or close"),
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Global shortcut")
                        .font(Theme.Typography.section)
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Open Clipboard Tool from any app")
                                .font(Theme.Typography.bodyMedium)
                            Text("Click the box, then press the keys you want to use. Include ⌘, ⌥ or ⌃.")
                                .font(Theme.Typography.secondary)
                                .foregroundStyle(Color.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 12)
                        ShortcutRecorder(model: model, prefs: prefs)
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.Radius.segment, style: .continuous)
                            .fill(Theme.subtleFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.segment, style: .continuous)
                            .strokeBorder(Theme.hairline)
                    )
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("In the Clipboard Tool window")
                        .font(Theme.Typography.section)
                    VStack(spacing: 0) {
                        ForEach(hints) { hint in
                            HStack {
                                Text(hint.title)
                                    .font(Theme.Typography.body)
                                Spacer()
                                Text(verbatim: hint.keys)
                                    .font(Theme.Typography.keycap)
                                    .padding(.horizontal, Theme.Space.s)
                                    .padding(.vertical, 3)
                                    .background(
                                        RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous)
                                            .fill(Theme.quietBadgeFill)
                                            .shadow(color: Theme.hairline, radius: 0, y: 1)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous)
                                            .strokeBorder(Theme.border, lineWidth: 0.75)
                                    )
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            if hint.id < hints.count - 1 {
                                Rectangle()
                                    .fill(Theme.hairline)
                                    .frame(height: 1)
                                    .padding(.horizontal, 14)
                            }
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: Theme.Radius.segment, style: .continuous)
                            .fill(Theme.subtleFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.segment, style: .continuous)
                            .strokeBorder(Theme.hairline)
                    )
                }

                Text("Tip: click an item to copy it, then press ⌘V in any app to paste.")
                    .font(Theme.Typography.secondary)
                    .foregroundStyle(Color.secondary)
            }
            .padding(Theme.Space.l)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous))
        .glassSurface(radius: Theme.Radius.panel)
    }
}

/// Click, then press a key combination to set the global shortcut.
struct ShortcutRecorder: View {
    @ObservedObject var model: AppModel
    @ObservedObject var prefs: Preferences
    @State var monitor: Any? = nil

    var body: some View {
        HStack(spacing: 6) {
            Button {
                if model.isRecordingShortcut { stopRecording() } else { startRecording() }
            } label: {
                Group {
                    if model.isRecordingShortcut {
                        Text("Press keys…")
                    } else if let combo = prefs.hotKey {
                        Text(verbatim: combo.displayString)
                    } else {
                        Text("Record shortcut")
                    }
                }
                .font(Theme.Typography.keycap)
                .foregroundStyle(model.isRecordingShortcut ? Theme.accentText : Color.primary)
                .frame(minWidth: 130)
                .padding(.horizontal, Theme.Space.m)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                        .fill(Theme.fieldFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                        .strokeBorder(model.isRecordingShortcut ? Theme.accent : Theme.border,
                                      lineWidth: model.isRecordingShortcut ? 1.5 : 1)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            .animation(Theme.Motion.hover, value: model.isRecordingShortcut)

            if !model.isRecordingShortcut {
                if prefs.hotKey != nil {
                    IconButton(systemName: "xmark.circle.fill", help: "Turn off the shortcut") {
                        prefs.hotKey = nil
                    }
                }
                if prefs.hotKey != HotKeyCombo.defaultCombo {
                    IconButton(systemName: "arrow.counterclockwise", help: "Use the default shortcut (⇧⌘V)") {
                        prefs.hotKey = HotKeyCombo.defaultCombo
                    }
                }
            }
        }
        .onChange(of: model.isRecordingShortcut) { _, recording in
            if !recording { removeMonitor() }
        }
        .onDisappear {
            stopRecording()
        }
    }

    private func startRecording() {
        model.isRecordingShortcut = true
        removeMonitor()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let keyCode = event.keyCode
            let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
            let characters = event.charactersIgnoringModifiers
            let consumed = MainActor.assumeIsolated { () -> Bool in
                guard model.isRecordingShortcut else { return false }
                record(keyCode: keyCode, modifiers: modifiers, characters: characters)
                return true
            }
            return consumed ? nil : event
        }
    }

    private func record(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, characters: String?) {
        let code = Int(keyCode)
        if code == kVK_Escape && modifiers.isEmpty {
            stopRecording()
            return
        }
        if (code == kVK_Delete || code == kVK_ForwardDelete) && modifiers.isEmpty {
            prefs.hotKey = nil
            stopRecording()
            return
        }
        guard modifiers.contains(.command) || modifiers.contains(.option) || modifiers.contains(.control) else {
            NSSound.beep()
            return
        }
        prefs.hotKey = HotKeyCombo(
            keyCode: UInt32(keyCode),
            carbonModifiers: HotKeyCombo.carbonFlags(from: modifiers),
            keyLabel: HotKeyCombo.label(keyCode: keyCode, characters: characters)
        )
        stopRecording()
    }

    private func stopRecording() {
        removeMonitor()
        if model.isRecordingShortcut { model.isRecordingShortcut = false }
    }

    private func removeMonitor() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
