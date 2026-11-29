// Shows a plain gradient "wallpaper" over the main display (above other apps, even full-screen
// ones, but below menus and popovers) so the demo recording doesn't capture personal windows.
// Clicks pass through it. Runs until killed.
//
//   swift backdrop.swift &
import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

// The first screen is the one with the menu bar (NSScreen.main follows the key window).
guard let screen = NSScreen.screens.first else { exit(1) }
let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
window.level = .floating
window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
window.ignoresMouseEvents = true
window.isOpaque = true
window.hasShadow = false

let view = NSView(frame: screen.frame)
view.wantsLayer = true
let gradient = CAGradientLayer()
gradient.frame = view.bounds
gradient.colors = [
    NSColor(red: 0.62, green: 0.80, blue: 0.86, alpha: 1).cgColor,
    NSColor(red: 0.55, green: 0.62, blue: 0.86, alpha: 1).cgColor,
    NSColor(red: 0.80, green: 0.66, blue: 0.84, alpha: 1).cgColor,
]
gradient.startPoint = CGPoint(x: 0, y: 1)
gradient.endPoint = CGPoint(x: 1, y: 0)
view.layer = gradient
window.contentView = view
window.orderFrontRegardless()

app.run()
