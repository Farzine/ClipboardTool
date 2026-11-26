import Foundation

/// App-wide constants. Edit the two values marked "SET ME" before submitting to the App Store.
enum AppInfo {
    static let name = "Clipboard Tool"

    /// SET ME: where "Suggest a feature" sends email.
    static let supportEmail = "support@kitegamesstudio.com"

    /// SET ME: the numeric Apple ID of the app from App Store Connect (App Information → Apple ID).
    /// While empty, "Rate us" uses the system review prompt instead of opening the App Store page.
    static let appStoreID = ""

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    static var feedbackURL: URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = supportEmail
        components.queryItems = [URLQueryItem(name: "subject", value: "\(name) feature suggestion")]
        return components.url
    }

    static var reviewURL: URL? {
        guard !appStoreID.isEmpty else { return nil }
        return URL(string: "macappstore://apps.apple.com/app/id\(appStoreID)?action=write-review")
    }
}
