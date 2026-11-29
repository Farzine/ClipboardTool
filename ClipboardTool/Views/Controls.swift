import SwiftUI

enum CheckState {
    case off, on, mixed
}

/// Rounded checkbox matching the extension's style.
struct CheckboxView: View {
    let state: CheckState
    let action: () -> Void
    @State var hovering = false

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous)
                    .fill(state == .off ? (hovering ? Theme.hoverFill : Color.clear) : Theme.accent)
                RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous)
                    .strokeBorder(state == .off ? Color.primary.opacity(hovering ? 0.45 : 0.28) : Theme.accent, lineWidth: 1.5)
                if state != .off {
                    Image(systemName: state == .on ? "checkmark" : "minus")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(Color.white)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .frame(width: Theme.Size.checkbox, height: Theme.Size.checkbox)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(Theme.Motion.hover, value: state)
        .animation(Theme.Motion.hover, value: hovering)
    }
}

/// Small borderless icon button with hover and pressed fills.
struct IconButton: View {
    let systemName: String
    let tint: Color?
    let size: CGFloat
    let help: LocalizedStringKey
    let isEnabled: Bool
    let action: () -> Void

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
                .symbolRenderingMode(.hierarchical)
        }
        .buttonStyle(IconButtonStyle(tint: tint))
        .disabled(!isEnabled)
        .help(help)
    }
}

struct IconButtonStyle: ButtonStyle {
    var tint: Color? = nil
    var side: CGFloat = Theme.Size.iconButton

    func makeBody(configuration: Configuration) -> some View {
        IconButtonBody(configuration: configuration, tint: tint, side: side)
    }
}

private struct IconButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let tint: Color?
    let side: CGFloat
    @Environment(\.isEnabled) var isEnabled
    @State var hovering = false

    var body: some View {
        let active = hovering && isEnabled
        configuration.label
            .foregroundStyle(tint ?? (active ? Theme.accent : Theme.iconForeground))
            .frame(width: side, height: side)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.icon, style: .continuous)
                    .fill(configuration.isPressed && isEnabled ? Theme.pressedFill : (active ? Theme.hoverFill : Color.clear))
            )
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.3)
            .onHover { hovering = $0 }
            .animation(Theme.Motion.hover, value: hovering)
    }
}

struct CloseButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 13, weight: .semibold))
        }
        .buttonStyle(IconButtonStyle(tint: Color.secondary))
        .help("Close")
    }
}

/// Filled (teal), quiet (grey) or destructive (red) button. The macOS 14–15 and
/// Reduce Transparency look for `themedButton`.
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
    @State var hovering = false

    var body: some View {
        configuration.label
            .font(Theme.Typography.button)
            .foregroundStyle(kind == .secondary ? Color.primary : Color.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                    .fill(Color.white.opacity(hovering && isEnabled && !configuration.isPressed ? 0.12 : 0))
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .animation(Theme.Motion.hover, value: hovering)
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
    let namespace: Namespace.ID
    let action: () -> Void
    @State var hovering = false

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(Theme.Typography.bodyMedium)
                .symbolRenderingMode(.hierarchical)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .foregroundStyle(isSelected ? Color.white : Color.primary.opacity(hovering ? 1 : 0.8))
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous)
                            .fill(Theme.accent.gradient)
                            .shadow(color: Theme.accent.opacity(0.35), radius: 3, y: 1)
                            .matchedGeometryEffect(id: "segment", in: namespace)
                    } else if hovering {
                        RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous)
                            .fill(Theme.hoverFill)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(Theme.Motion.hover, value: hovering)
    }
}

/// Dims the popover and shows a card (settings, editor) on top.
struct OverlayContainer<Content: View>: View {
    let onDismiss: () -> Void
    @ViewBuilder let content: () -> Content
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State var appeared = false

    var body: some View {
        ZStack {
            Theme.dim
                .contentShape(Rectangle())
                .onTapGesture(perform: onDismiss)
            content()
                .scaleEffect(appeared || reduceMotion ? 1 : 0.97)
        }
        .transition(.opacity)
        .onAppear {
            withAnimation(Theme.Motion.snappy) { appeared = true }
        }
    }
}

struct ToastView: View {
    let toast: ToastMessage
    let onUndo: () -> Void
    @State var undoHovering = false

    var body: some View {
        HStack(spacing: 14) {
            Text(toast.text)
                .font(Theme.Typography.bodyMedium)
                .lineLimit(2)
            if toast.canUndo {
                Button("Undo", action: onUndo)
                    .buttonStyle(.plain)
                    .font(Theme.Typography.button)
                    .foregroundStyle(Theme.accentText)
                    .opacity(undoHovering ? 0.75 : 1)
                    .onHover { undoHovering = $0 }
            }
        }
        .padding(.horizontal, Theme.Space.l)
        .padding(.vertical, 10)
        .glassSurface(in: Capsule(), elevated: true)
    }
}

/// Animated angular-gradient ring shown around the focused search field.
struct GlowRing: View {
    let radius: CGFloat
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var body: some View {
        Group {
            if reduceMotion {
                // No moving glow; a plain border keeps focus visible.
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Theme.accent, lineWidth: 1.5)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                    let turns = context.date.timeIntervalSinceReferenceDate / Theme.Motion.glowPeriod
                    ring(angle: .degrees(turns.truncatingRemainder(dividingBy: 1) * 360))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func ring(angle: Angle) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let gradient = AngularGradient(colors: Theme.glowColors, center: .center, angle: angle)
        return ZStack {
            shape.stroke(gradient, lineWidth: 3)
                .blur(radius: 5)
                .opacity(0.55)
            shape.strokeBorder(gradient, lineWidth: 1.5)
        }
    }
}

/// Plain button that brightens on hover and dims while pressed.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PressableBody(configuration: configuration)
    }
}

private struct PressableBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) var isEnabled
    @State var hovering = false

    var body: some View {
        configuration.label
            .brightness(hovering && isEnabled && !configuration.isPressed ? 0.04 : 0)
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
            .onHover { hovering = $0 }
            .animation(Theme.Motion.hover, value: hovering)
    }
}
