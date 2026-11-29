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
                        .font(Theme.Typography.cardTitle)
                } else {
                    Text("Edit item")
                        .font(Theme.Typography.cardTitle)
                }
                Spacer()
                CloseButton {
                    model.cancelEditor()
                }
            }

            TextEditor(text: editorText)
                .font(Theme.Typography.mono)
                .scrollContentBackground(.hidden)
                .padding(Theme.Space.s)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                        .fill(Theme.fieldFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                        .strokeBorder(focused ? Theme.accent : Theme.border, lineWidth: focused ? 1.5 : 1)
                )
                .focused($focused)
                .animation(Theme.Motion.hover, value: focused)

            HStack(spacing: 10) {
                Text("Characters: \(text.count)")
                    .font(Theme.Typography.secondary)
                    .monospacedDigit()
                    .foregroundStyle(Color.secondary)
                Text("⌘↩ saves · Esc cancels")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("Cancel") {
                    model.cancelEditor()
                }
                .themedButton(.secondary)
                Button("Save") {
                    model.commitEditor()
                }
                .themedButton()
                .disabled(text.isEmpty)
            }
        }
        .padding(Theme.Space.card)
        .frame(width: Theme.Size.editorCard.width, height: Theme.Size.editorCard.height)
        .glassSurface(radius: Theme.Radius.card, elevated: true)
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
