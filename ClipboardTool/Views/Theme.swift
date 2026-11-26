import AppKit
import SwiftUI

/// Colors used across the app. Most are translucent so they work in both light and dark mode.
enum Theme {
    /// The teal accent from the Clipboard Tool extension.
    static let accent = Color(red: 0.282, green: 0.647, blue: 0.741)
    static let border = Color.primary.opacity(0.12)
    static let subtleFill = Color.primary.opacity(0.035)
    static let fieldFill = Color.primary.opacity(0.055)
    static let badgeFill = Color.primary.opacity(0.10)
    static let segmentFill = Color.primary.opacity(0.07)
    static let hoverFill = Color.primary.opacity(0.05)
    static let highlightFill = Color(red: 0.282, green: 0.647, blue: 0.741).opacity(0.17)
    static let selectedFill = Color(red: 0.282, green: 0.647, blue: 0.741).opacity(0.09)
    static let cardFill = Color(nsColor: .windowBackgroundColor)
    static let dim = Color.black.opacity(0.35)
    static let destructive = Color(red: 0.86, green: 0.30, blue: 0.30)
}
