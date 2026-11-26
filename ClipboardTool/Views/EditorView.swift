import SwiftUI

/// Card for editing an item or adding a new one.
struct EditorView: View {
    @ObservedObject var model: AppModel
    @FocusState var focused: Bool

    init(model: AppModel) {
        self.model = model
    }

    var body: some View {
        let isNew = model.editor?.itemID == nil
        let text = model.editor?.text ?? ""

        VStack(alignment: .leading, spacing: 14) {
            HStack {
                if isNew {
                    Text("New item")
                        .font(.system(size: 18, weight: .bold))
                } else {
                    Text("Edit item")
                        .font(.system(size: 18, weight: .bold))
                }
                Spacer()
                CloseButton {
                    model.cancelEditor()
                }
            }

            TextEditor(text: editorText)
                .font(.system(size: 13, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Theme.fieldFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(focused ? Theme.accent : Theme.border, lineWidth: focused ? 1.5 : 1)
                )
                .focused($focused)

            HStack(spacing: 10) {
                Text("Characters: \(text.count)")
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(Color.secondary)
                Text("⌘↩ saves · Esc cancels")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("Cancel") {
                    model.cancelEditor()
                }
                .buttonStyle(AccentButtonStyle(kind: .secondary))
                Button("Save") {
                    model.commitEditor()
                }
                .buttonStyle(AccentButtonStyle())
                .disabled(text.isEmpty)
            }
        }
        .padding(22)
        .frame(width: 560, height: 430)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.cardFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.border)
        )
        .shadow(color: Color.black.opacity(0.3), radius: 24, y: 8)
        .onAppear {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(80))
                focused = true
            }
        }
    }

    private var editorText: Binding<String> {
        Binding(
            get: { model.editor?.text ?? "" },
            set: { model.editor?.text = $0 }
        )
    }
}
