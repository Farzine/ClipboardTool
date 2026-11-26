import Foundation

/// One entry in the clipboard history.
struct ClipItem: Identifiable, Codable, Equatable, Hashable {
    let id: UUID
    var text: String
    /// When the text was first captured.
    var createdAt: Date
    /// When the text was last copied (by the user or from this app). History is sorted by this, newest first.
    var lastCopiedAt: Date
    var isFavorite: Bool
    /// Cached so rows don't count characters of very large items on every redraw.
    var characterCount: Int

    init(id: UUID = UUID(), text: String, createdAt: Date = Date(), lastCopiedAt: Date? = nil, isFavorite: Bool = false) {
        self.id = id
        self.text = text
        self.createdAt = createdAt
        self.lastCopiedAt = lastCopiedAt ?? createdAt
        self.isFavorite = isFavorite
        self.characterCount = text.count
    }

    mutating func updateText(_ newText: String) {
        text = newText
        characterCount = newText.count
    }

    /// A single-line preview for list rows.
    var preview: String {
        let head = text.prefix(400)
        var result = ""
        result.reserveCapacity(head.count)
        var lastWasSpace = false
        for character in head {
            if character.isNewline || character == "\t" {
                if !lastWasSpace { result.append(" ") }
                lastWasSpace = true
            } else {
                result.append(character)
                lastWasSpace = character == " "
            }
        }
        let trimmed = result.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "␣" : trimmed
    }

    /// Text shown in the hover tooltip (kept short so huge items don't create huge tooltips).
    var tooltip: String {
        text.count > 1200 ? String(text.prefix(1200)) + "…" : text
    }
}
