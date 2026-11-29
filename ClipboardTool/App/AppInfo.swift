import Foundation

/// App-wide constants.
enum AppInfo {
    static let name = "Clipboard Tool"

    /// Support contact shown in the App Store listing and privacy policy.
    static let supportEmail = "alfezafarzine@gmail.com"

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }
}
