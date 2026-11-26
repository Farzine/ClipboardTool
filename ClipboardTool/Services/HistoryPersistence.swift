import Foundation

/// Reads and writes the history as JSON in Application Support.
/// Inside the App Sandbox this resolves to ~/Library/Containers/<bundle id>/Data/Library/Application Support.
final class HistoryPersistence: @unchecked Sendable {
    let fileURL: URL
    private let queue = DispatchQueue(label: "com.kitegamesstudio.clipboardtool.persistence", qos: .utility)

    init() {
        let fileManager = FileManager.default
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        let folder = base.appendingPathComponent("Clipboard Tool", isDirectory: true)
        try? fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        fileURL = folder.appendingPathComponent("history.json")
    }

    func load() -> [ClipItem] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        do {
            let data = try Data(contentsOf: fileURL)
            return try JSONDecoder().decode([ClipItem].self, from: data)
        } catch {
            // Keep the unreadable file instead of silently overwriting it later.
            let stamp = Int(Date().timeIntervalSince1970)
            let backup = fileURL.deletingLastPathComponent().appendingPathComponent("history-unreadable-\(stamp).json")
            try? FileManager.default.copyItem(at: fileURL, to: backup)
            return []
        }
    }

    func save(_ items: [ClipItem], synchronously: Bool = false) {
        guard let data = try? JSONEncoder().encode(items) else { return }
        let url = fileURL
        if synchronously {
            queue.sync {
                _ = try? data.write(to: url, options: [.atomic])
            }
        } else {
            queue.async {
                _ = try? data.write(to: url, options: [.atomic])
            }
        }
    }
}
