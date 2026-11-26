import Foundation

/// One item read from an import file.
struct ImportedClip {
    var text: String
    var createdAt: Date?
    var lastCopiedAt: Date?
    var isFavorite: Bool
}

enum HistoryTransferError: LocalizedError {
    case unreadable
    case empty

    var errorDescription: String? {
        switch self {
        case .unreadable:
            return String(localized: "This file isn't a Clipboard Tool backup or a text file.")
        case .empty:
            return String(localized: "No items were found in this file.")
        }
    }
}

/// Backup format plus a forgiving importer that also understands other clipboard tools'
/// JSON exports (arrays of strings or of objects with a text/content/value field) and plain text files.
enum HistoryTransfer {
    private struct BackupFile: Codable {
        var app: String
        var formatVersion: Int
        var exportedAt: Date
        var items: [BackupItem]
    }

    private struct BackupItem: Codable {
        var text: String
        var createdAt: Date
        var lastCopiedAt: Date
        var isFavorite: Bool
    }

    static func exportData(_ items: [ClipItem]) throws -> Data {
        let file = BackupFile(
            app: AppInfo.name,
            formatVersion: 1,
            exportedAt: Date(),
            items: items.map {
                BackupItem(text: $0.text, createdAt: $0.createdAt, lastCopiedAt: $0.lastCopiedAt, isFavorite: $0.isFavorite)
            }
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(file)
    }

    static func parse(_ data: Data) throws -> [ImportedClip] {
        var result: [ImportedClip] = []
        if let json = try? JSONSerialization.jsonObject(with: data) {
            guard let array = findArray(in: json) else { throw HistoryTransferError.unreadable }
            for element in array {
                if let clip = clip(from: element) { result.append(clip) }
            }
        } else if let text = String(data: data, encoding: .utf8) {
            // Plain text: one item per non-empty line.
            for line in text.components(separatedBy: .newlines) where !line.trimmingCharacters(in: .whitespaces).isEmpty {
                result.append(ImportedClip(text: line, createdAt: nil, lastCopiedAt: nil, isFavorite: false))
            }
        } else {
            throw HistoryTransferError.unreadable
        }
        if result.isEmpty { throw HistoryTransferError.empty }
        return result
    }

    // MARK: - Helpers

    private static let textKeys = ["text", "content", "value", "data", "clip", "body", "string", "item"]
    private static let lastCopiedKeys = ["lastCopiedAt", "lastCopied", "copiedAt", "updatedAt", "timestamp", "date", "time"]
    private static let createdKeys = ["createdAt", "created", "addedAt", "dateAdded"]
    private static let favoriteKeys = ["isFavorite", "favorite", "favourite", "starred", "isStarred", "pinned", "isPinned"]
    private static let arrayKeys = ["items", "history", "clips", "clipboard", "entries", "data", "list"]

    private static func findArray(in json: Any) -> [Any]? {
        if let array = json as? [Any] { return array }
        guard let dictionary = json as? [String: Any] else { return nil }
        for key in arrayKeys {
            if let array = dictionary[key] as? [Any] { return array }
        }
        for value in dictionary.values {
            if let array = value as? [Any] { return array }
        }
        return nil
    }

    private static func clip(from element: Any) -> ImportedClip? {
        if let string = element as? String {
            return ImportedClip(text: string, createdAt: nil, lastCopiedAt: nil, isFavorite: false)
        }
        guard let object = element as? [String: Any] else { return nil }
        guard let text = textKeys.compactMap({ object[$0] as? String }).first else { return nil }
        let lastCopied = lastCopiedKeys.compactMap({ HistoryTransfer.parseDate(object[$0]) }).first
        let created = createdKeys.compactMap({ HistoryTransfer.parseDate(object[$0]) }).first
        let favorite = favoriteKeys.compactMap({ (object[$0] as? NSNumber)?.boolValue }).first ?? false
        return ImportedClip(text: text, createdAt: created, lastCopiedAt: lastCopied, isFavorite: favorite)
    }

    private static func parseDate(_ value: Any?) -> Date? {
        guard let value else { return nil }
        if let number = value as? NSNumber {
            let raw = number.doubleValue
            if raw > 100_000_000_000 { return Date(timeIntervalSince1970: raw / 1000) } // milliseconds
            if raw > 0 { return Date(timeIntervalSince1970: raw) }
            return nil
        }
        if let string = value as? String {
            let withFraction = ISO8601DateFormatter()
            withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = withFraction.date(from: string) { return date }
            if let date = ISO8601DateFormatter().date(from: string) { return date }
            if let raw = Double(string) { return parseDate(NSNumber(value: raw)) }
        }
        return nil
    }
}
