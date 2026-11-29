import AppKit
import SwiftUI

/// Design tokens: colors, radii, spacing, sizes, type and motion used across the app.
/// Most colors are translucent so they work in both light and dark mode.
enum Theme {
    // MARK: Colors

    /// The teal accent from the Clipboard Tool extension.
    static let accent = Color(red: 0.282, green: 0.647, blue: 0.741)
    static let destructive = Color(red: 0.86, green: 0.30, blue: 0.30)
    static let warning = Color.orange
    /// Accent and warning for small text: darker in light mode so it stays above 4.5:1 contrast.
    static let accentText = adaptive(light: NSColor(red: 0.09, green: 0.42, blue: 0.50, alpha: 1),
                                     dark: NSColor(red: 0.40, green: 0.76, blue: 0.85, alpha: 1))
    static let warningText = adaptive(light: NSColor(red: 0.66, green: 0.30, blue: 0.0, alpha: 1), dark: .systemOrange)

    static let border = Color.primary.opacity(0.12)
    static let strongBorder = Color.primary.opacity(0.38)
    static let hairline = Color.primary.opacity(0.08)
    static let subtleFill = Color.primary.opacity(0.035)
    static let fieldFill = Color.primary.opacity(0.055)
    static let badgeFill = Color.primary.opacity(0.10)
    static let quietBadgeFill = Color.primary.opacity(0.06)
    static let segmentFill = Color.primary.opacity(0.07)
    static let hoverFill = Color.primary.opacity(0.06)
    static let pressedFill = Color.primary.opacity(0.11)
    static let highlightFill = accent.opacity(0.20)
    static let selectedFill = accent.opacity(0.10)
    static let iconForeground = Color.primary.opacity(0.75)
    /// Opaque fills used when Reduce Transparency is on, and as the fallback card color.
    static let cardFill = Color(nsColor: .windowBackgroundColor)
    static let solidPanelFill = Color(nsColor: .controlBackgroundColor)
    static let dim = Color.black.opacity(0.22)
    static let shadow = Color.black.opacity(0.22)
    /// Apple Intelligence–style hues for the focused search ring.
    static let glowColors: [Color] = [
        accent,
        Color(red: 0.35, green: 0.48, blue: 1.0),
        Color(red: 0.69, green: 0.40, blue: 1.0),
        Color(red: 1.0, green: 0.42, blue: 0.62),
        Color(red: 1.0, green: 0.62, blue: 0.30),
        accent,
    ]

    private static func adaptive(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light })
    }

    // MARK: Shape, spacing, size

    enum Radius {
        static let small: CGFloat = 5
        static let icon: CGFloat = 6
        static let row: CGFloat = 7
        static let control: CGFloat = 8
        static let segment: CGFloat = 10
        static let panel: CGFloat = 12
        static let card: CGFloat = 16
    }

    enum Space {
        static let hairline: CGFloat = 2
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
        static let popoverTop: CGFloat = 14
        static let popoverBottom: CGFloat = 10
        static let section: CGFloat = 14
        static let rowVertical: CGFloat = 7
        static let toolbarVertical: CGFloat = 8
        static let card: CGFloat = 22
        static let settingsContent: CGFloat = 32
    }

    enum Size {
        static let iconButton: CGFloat = 28
        static let checkbox: CGFloat = 18
        static let control: CGFloat = 34
        static let field: CGFloat = 36
        static let searchWidth: CGFloat = 250
        static let badge = CGSize(width: 100, height: 24)
        static let countColumn: CGFloat = 48
        static let settingsCard = CGSize(width: 580, height: 530)
        static let editorCard = CGSize(width: 560, height: 430)
    }

    // MARK: Type (SF Pro; rounded monospaced digits for counts and badges)

    enum Typography {
        static let title = Font.system(size: 18, weight: .bold)
        static let cardTitle = Font.system(size: 19, weight: .bold)
        static let section = Font.system(size: 15, weight: .semibold)
        static let rowTitle = Font.system(size: 14, weight: .semibold)
        static let body = Font.system(size: 13.5)
        static let bodyMedium = Font.system(size: 13.5, weight: .medium)
        static let field = Font.system(size: 14)
        static let secondary = Font.system(size: 12.5)
        static let caption = Font.system(size: 11)
        static let button = Font.system(size: 13, weight: .semibold)
        static let badge = Font.system(size: 10.5, weight: .semibold, design: .rounded).monospacedDigit()
        static let pill = Font.system(size: 11, weight: .bold, design: .rounded)
        static let count = Font.system(size: 13, design: .rounded).monospacedDigit()
        static let keycap = Font.system(size: 12.5, weight: .semibold, design: .rounded)
        static let mono = Font.system(size: 13, design: .monospaced)
        static let icon = Font.system(size: 15, weight: .regular)
        static let iconLarge = Font.system(size: 17, weight: .regular)
    }

    // MARK: Motion

    enum Motion {
        static let hover = Animation.easeOut(duration: 0.15)
        static let fade = Animation.easeOut(duration: 0.18)
        static let snappy = Animation.spring(response: 0.25, dampingFraction: 0.86)
        static let toast = Animation.spring(response: 0.25, dampingFraction: 0.8)
        /// Seconds per turn of the search glow ring.
        static let glowPeriod: Double = 6
    }
}

// MARK: - Glass surfaces

/// Liquid Glass on macOS 26, a material with a hairline on macOS 14–15, and a solid fill
/// when Reduce Transparency is on.
struct GlassSurface<S: InsettableShape>: ViewModifier {
    let shape: S
    var tint: Color? = nil
    var interactive = false
    var elevated = false
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.colorSchemeContrast) var contrast

    func body(content: Content) -> some View {
        surface(content)
            .overlay(shape.strokeBorder(borderColor, lineWidth: borderWidth))
            .shadow(color: elevated ? Theme.shadow : .clear, radius: elevated ? 24 : 0, y: elevated ? 8 : 0)
    }

    @ViewBuilder
    private func surface(_ content: Content) -> some View {
        if reduceTransparency {
            content.background(shape.fill(tint ?? (elevated ? Theme.cardFill : Theme.solidPanelFill)))
        } else {
#if compiler(>=6.2)
            if #available(macOS 26, *) {
                // Cards float over the list, so they get a backing tint to keep their text legible.
                content.glassEffect(Glass.regular.tint(tint ?? (elevated ? Theme.cardFill.opacity(0.6) : nil))
                    .interactive(interactive), in: shape)
            } else {
                fallback(content)
            }
#else
            fallback(content)
#endif
        }
    }

    @ViewBuilder
    private func fallback(_ content: Content) -> some View {
        if let tint {
            content.background(shape.fill(tint))
        } else if elevated {
            content.background(.thickMaterial, in: shape)
        } else {
            content.background(.ultraThinMaterial, in: shape)
        }
    }

    private var usesGlass: Bool {
        guard !reduceTransparency else { return false }
#if compiler(>=6.2)
        if #available(macOS 26, *) { return true }
#endif
        return false
    }

    private var borderColor: Color {
        if contrast == .increased { return Theme.strongBorder }
        // Glass draws its own edge; the hairline is for materials and solid fills.
        if usesGlass || tint != nil { return .clear }
        return Theme.border
    }

    private var borderWidth: CGFloat { contrast == .increased ? 1 : 0.75 }
}

extension View {
    func glassSurface(radius: CGFloat, tint: Color? = nil, interactive: Bool = false, elevated: Bool = false) -> some View {
        modifier(GlassSurface(shape: RoundedRectangle(cornerRadius: radius, style: .continuous),
                              tint: tint, interactive: interactive, elevated: elevated))
    }

    func glassSurface<S: InsettableShape>(in shape: S, tint: Color? = nil, interactive: Bool = false, elevated: Bool = false) -> some View {
        modifier(GlassSurface(shape: shape, tint: tint, interactive: interactive, elevated: elevated))
    }

    /// Glass buttons on macOS 26, the filled `AccentButtonStyle` elsewhere.
    func themedButton(_ kind: AccentButtonStyle.Kind = .primary) -> some View {
        modifier(ThemedButton(kind: kind))
    }
}

/// Groups nearby glass shapes so they blend and animate together on macOS 26.
struct GlassGroup<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
#if compiler(>=6.2)
        if #available(macOS 26, *) {
            GlassEffectContainer(content: content)
        } else {
            content()
        }
#else
        content()
#endif
    }
}

struct ThemedButton: ViewModifier {
    let kind: AccentButtonStyle.Kind
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.buttonStyle(AccentButtonStyle(kind: kind))
        } else {
#if compiler(>=6.2)
            if #available(macOS 26, *) {
                glass(content)
            } else {
                content.buttonStyle(AccentButtonStyle(kind: kind))
            }
#else
            content.buttonStyle(AccentButtonStyle(kind: kind))
#endif
        }
    }

#if compiler(>=6.2)
    @available(macOS 26, *)
    @ViewBuilder
    private func glass(_ content: Content) -> some View {
        let label = content.font(Theme.Typography.button).controlSize(.large)
        switch kind {
        case .primary: label.buttonStyle(.glassProminent).tint(Theme.accent)
        case .destructive: label.buttonStyle(.glassProminent).tint(Theme.destructive)
        case .secondary: label.buttonStyle(.glass).tint(nil)
        }
    }
#endif
}
