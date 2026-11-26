import SwiftUI

enum CheckState {
    case off, on, mixed
}

/// Rounded checkbox matching the extension's style.
struct CheckboxView: View {
    let state: CheckState
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(state == .off ? Color.clear : Theme.accent)
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(state == .off ? Color.primary.opacity(0.28) : Theme.accent, lineWidth: 1.5)
                if state == .on {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(Color.white)
                } else if state == .mixed {
                    Image(systemName: "minus")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(Color.white)
                }
            }
            .frame(width: 18, height: 18)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Small borderless icon button with a hover color.
struct IconButton: View {
    let systemName: String
    let tint: Color?
    let size: CGFloat
    let help: LocalizedStringKey
    let isEnabled: Bool
    let action: () -> Void
    @State var hovering = false

    init(systemName: String, tint: Color? = nil, size: CGFloat = 15, help: LocalizedStringKey,
         isEnabled: Bool = true, action: @escaping () -> Void) {
        self.systemName = systemName
        self.tint = tint
        self.size = size
        self.help = help
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size, weight: .regular))
                .foregroundStyle(tint ?? (hovering && isEnabled ? Theme.accent : Color.primary.opacity(0.75)))
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.35)
        .onHover { hovering = $0 }
        .help(help)
    }
}

struct CloseButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.secondary)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Close")
    }
}

/// Filled (teal), quiet (grey) or destructive (red) button.
struct AccentButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, destructive }
    var kind: Kind = .primary

    func makeBody(configuration: Configuration) -> some View {
        AccentButtonBody(configuration: configuration, kind: kind)
    }
}

struct AccentButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let kind: AccentButtonStyle.Kind
    @Environment(\.isEnabled) var isEnabled

    var body: some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(kind == .secondary ? Color.primary : Color.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(fill)
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
            .contentShape(Rectangle())
    }

    private var fill: Color {
        switch kind {
        case .primary: return Theme.accent
        case .secondary: return Theme.badgeFill
        case .destructive: return Theme.destructive
        }
    }
}

/// One button of the All / Favorites / Shortcuts switcher.
struct SegmentButton: View {
    let title: LocalizedStringKey
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void
    @State var hovering = false

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 13.5, weight: .medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .foregroundStyle(isSelected ? Color.white : Color.primary.opacity(hovering ? 1 : 0.8))
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isSelected ? Theme.accent : (hovering ? Theme.hoverFill : Color.clear))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// Dims the popover and shows a card (settings, editor) on top.
struct OverlayContainer<Content: View>: View {
    let onDismiss: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack {
            Theme.dim
                .contentShape(Rectangle())
                .onTapGesture(perform: onDismiss)
            content()
        }
        .transition(.opacity)
    }
}

struct ToastView: View {
    let toast: ToastMessage
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Text(toast.text)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(2)
            if toast.canUndo {
                Button("Undo", action: onUndo)
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.accent)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Capsule().fill(.regularMaterial))
        .overlay(Capsule().strokeBorder(Theme.border))
        .shadow(color: Color.black.opacity(0.18), radius: 10, y: 4)
    }
}
