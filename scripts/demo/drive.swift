// Small helper for the demo and screenshot scripts.
//
//   swift drive.swift window         -> "x y w h id" of the open popover window
//   swift drive.swift click X Y      -> left-click at global point (top-left origin)
//   swift drive.swift rclick X Y     -> right-click at global point
//   swift drive.swift move X Y       -> move the pointer
//   swift drive.swift screen         -> "w h" of the main display
//   swift drive.swift key CODE [cmd,shift,opt,ctrl] -> press a key (virtual key code)
//   swift drive.swift type TEXT      -> type text
//   swift drive.swift copy TEXT      -> put text on the clipboard in one step
//
// Coordinates use the same top-left origin as `screencapture -R`.
// Clicking and typing need Accessibility permission for the app running this script.
// (CGEvents instead of System Events keystrokes, which also need Automation permission.)
import AppKit
import CoreGraphics

let owner = "Clipboard Tool"
let args = CommandLine.arguments.dropFirst()

func windows() -> [[String: Any]] {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    return list.filter { ($0[kCGWindowOwnerName as String] as? String) == owner }
}

func rect(_ info: [String: Any]) -> CGRect {
    let bounds = info[kCGWindowBounds as String] as! CFDictionary
    return CGRect(dictionaryRepresentation: bounds) ?? .zero
}

func post(_ type: CGEventType, _ point: CGPoint, button: CGMouseButton = .left) {
    CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: button)?
        .post(tap: .cghidEventTap)
}

func key(_ code: CGKeyCode, _ flags: CGEventFlags = [], text: String? = nil) {
    for down in [true, false] {
        guard let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down) else { continue }
        event.flags = flags
        if let text { event.keyboardSetUnicodeString(stringLength: text.utf16.count, unicodeString: Array(text.utf16)) }
        event.post(tap: .cghidEventTap)
        usleep(20_000)
    }
}

switch args.first {
case "window":
    guard let info = windows().first(where: { rect($0).width > 300 }) else { exit(1) }
    let r = rect(info)
    print(Int(r.minX), Int(r.minY), Int(r.width), Int(r.height), info[kCGWindowNumber as String] as? Int ?? 0)
case "click":
    let p = CGPoint(x: Double(args.dropFirst().first!)!, y: Double(args.dropFirst(2).first!)!)
    post(.mouseMoved, p)
    usleep(120_000)
    post(.leftMouseDown, p)
    usleep(60_000)
    post(.leftMouseUp, p)
case "rclick":
    let p = CGPoint(x: Double(args.dropFirst().first!)!, y: Double(args.dropFirst(2).first!)!)
    post(.mouseMoved, p)
    usleep(120_000)
    post(.rightMouseDown, p, button: .right)
    usleep(60_000)
    post(.rightMouseUp, p, button: .right)
case "screen":
    let bounds = CGDisplayBounds(CGMainDisplayID())
    print(Int(bounds.width), Int(bounds.height))
case "move":
    post(.mouseMoved, CGPoint(x: Double(args.dropFirst().first!)!, y: Double(args.dropFirst(2).first!)!))
case "key":
    var flags: CGEventFlags = []
    for name in (args.dropFirst(2).first ?? "").split(separator: ",") {
        switch name {
        case "cmd": flags.insert(.maskCommand)
        case "shift": flags.insert(.maskShift)
        case "opt": flags.insert(.maskAlternate)
        case "ctrl": flags.insert(.maskControl)
        default: break
        }
    }
    key(CGKeyCode(args.dropFirst().first!)!, flags)
case "type":
    for character in args.dropFirst().joined(separator: " ") {
        key(0, text: String(character))
        usleep(70_000)
    }
case "copy":
    // pbcopy clears the pasteboard and writes later; a poll in between sees an empty clipboard.
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(args.dropFirst().joined(separator: " "), forType: .string)
default:
    FileHandle.standardError.write("usage: drive.swift window|screen|click X Y|rclick X Y|move X Y|key CODE [mods]|type TEXT|copy TEXT\n".data(using: .utf8)!)
    exit(2)
}
