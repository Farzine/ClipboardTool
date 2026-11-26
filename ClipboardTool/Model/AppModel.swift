import AppKit
import Combine
import SwiftUI

/// Things the model needs from whoever shows the popover.
@MainActor
protocol PopoverHost: AnyObject {
    func closePopover()
    func runImport()
    func runExport()
}

enum MainTab: String {
    case all, favorites, shortcuts
}

enum SettingsTab: String, CaseIterable, Identifiable {
    case general, storage, language

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .general: return "General"
        case .storage: return "Storage"
        case .language: return "Language"
        }
    }

    var systemImage: String {
        switch self {
        case .general: return "slider.horizontal.3"
        case .storage: return "internaldrive"
        case .language: return "globe"
        }
    }
}

struct EditorState: Equatable {
    /// nil when adding a new item.
    var itemID: UUID?
    var text: String
}

struct ToastMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let canUndo: Bool
}

/// Owns the clipboard history and the popover's UI state.
@MainActor
final class AppModel: ObservableObject {
    // MARK: Data

    /// Newest first (sorted by `lastCopiedAt`).
    @Published private(set) var items: [ClipItem] = []
    /// The item that matches what is on the clipboard right now ("COPIED" badge).
    @Published private(set) var currentItemID: UUID?

    // MARK: UI state

    @Published var tab: MainTab = .all {
        didSet {
            guard oldValue != tab else { return }
            selection.removeAll()
            resetHighlight()
        }
    }

    @Published var searchText = "" {
        didSet {
            guard oldValue != searchText else { return }
            if tab == .shortcuts && !searchText.isEmpty { tab = .all }
            pruneSelection()
            resetHighlight()
        }
    }

    @Published var selection: Set<UUID> = []
    @Published var highlightedID: UUID?
    @Published var showSettings = false
    @Published var settingsTab: SettingsTab = .general
    @Published var editor: EditorState?
    @Published var toast: ToastMessage?
    @Published var isRecordingShortcut = false
    @Published var pasteboardAccessDenied = false
    @Published private(set) var focusSearchToken = 0

    let prefs: Preferences
    weak var host: PopoverHost?

    private let monitor: ClipboardMonitor
    private let persistence: HistoryPersistence
    private var saveTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var retentionTask: Task<Void, Never>?
    private var undoBuffer: [ClipItem] = []
    private var cancellables: Set<AnyCancellable> = []

    init(prefs: Preferences) {
        self.prefs = prefs
        self.monitor = ClipboardMonitor()
        self.persistence = HistoryPersistence()
        self.items = persistence.load().sorted { $0.lastCopiedAt > $1.lastCopiedAt }

        monitor.skipConcealed = prefs.skipPasswords
        monitor.onChange = { [weak self] event in
            self?.handle(event)
        }

        // @Published emits on the main thread whenever the setting changes.
        prefs.$captureEnabled
            .dropFirst()
            .sink { [weak self] enabled in
                guard let self else { return }
                MainActor.assumeIsolated {
                    if enabled { self.monitor.start() } else { self.monitor.stop() }
                }
            }
            .store(in: &cancellables)

        prefs.$skipPasswords
            .dropFirst()
            .sink { [weak self] skip in
                guard let self else { return }
                MainActor.assumeIsolated {
                    self.monitor.skipConcealed = skip
                }
            }
            .store(in: &cancellables)
    }

    /// Starts watching the clipboard and enforcing the storage rules.
    func start() {
        if prefs.captureEnabled { monitor.start() }
        refreshAccessState()
        applyRetention()
        retentionTask?.cancel()
        retentionTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(15 * 60))
                self?.applyRetention()
            }
        }
    }

    // MARK: - Derived data

    var visibleItems: [ClipItem] {
        let base = tab == .favorites ? items.filter { $0.isFavorite } : items
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return base }
        return base.filter { $0.text.localizedCaseInsensitiveContains(query) }
    }

    /// Selected items that are currently visible, in display order (newest first).
    var selectedVisibleItems: [ClipItem] {
        visibleItems.filter { selection.contains($0.id) }
    }

    var highlightedItem: ClipItem? {
        guard let highlightedID else { return nil }
        return items.first { $0.id == highlightedID }
    }

    // MARK: - Clipboard capture

    private func handle(_ event: ClipboardMonitor.Event) {
        switch event {
        case .ignored:
            currentItemID = nil
        case .text(let text):
            capture(text)
        }
    }

    private func capture(_ text: String) {
        if !prefs.saveEmptyItems && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            currentItemID = nil
            return
        }
        if prefs.skipPasswords && SecretDetector.looksLikeSecret(text) {
            currentItemID = nil
            return
        }
        upsertAndPromote(text)
    }

    /// Moves an existing item with the same text to the top, or adds a new one.
    @discardableResult
    private func upsertAndPromote(_ text: String) -> UUID {
        let now = Date()
        var list = items
        let item: ClipItem
        if let index = list.firstIndex(where: { $0.text == text }) {
            var existing = list.remove(at: index)
            existing.lastCopiedAt = now
            item = existing
        } else {
            item = ClipItem(text: text, createdAt: now)
        }
        list.insert(item, at: 0)
        items = list
        currentItemID = item.id
        applyRetention(save: false)
        scheduleSave()
        return item.id
    }

    private func writeToPasteboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        monitor.markOwnWrite()
    }

    // MARK: - Item actions

    func copy(_ item: ClipItem, closeAfter: Bool = false) {
        writeToPasteboard(item.text)
        var list = items
        if let index = list.firstIndex(where: { $0.id == item.id }) {
            var updated = list.remove(at: index)
            updated.lastCopiedAt = Date()
            list.insert(updated, at: 0)
            items = list
        }
        currentItemID = item.id
        highlightedID = item.id
        scheduleSave()
        if closeAfter { host?.closePopover() }
    }

    func toggleFavorite(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isFavorite.toggle()
        pruneSelection()
        scheduleSave()
    }

    func toggleSelection(_ id: UUID) {
        if selection.contains(id) {
            selection.remove(id)
        } else {
            selection.insert(id)
        }
    }

    func toggleSelectAll() {
        let ids = Set(visibleItems.map { $0.id })
        if !ids.isEmpty && ids.isSubset(of: selection) {
            selection.subtract(ids)
        } else {
            selection.formUnion(ids)
        }
    }

    func delete(ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        let removed = items.filter { ids.contains($0.id) }
        guard !removed.isEmpty else { return }
        items.removeAll { ids.contains($0.id) }
        selection.subtract(ids)
        if let currentItemID, ids.contains(currentItemID) { self.currentItemID = nil }
        if let highlightedID, ids.contains(highlightedID) { resetHighlight() }
        undoBuffer = removed
        scheduleSave()
        let message = removed.count == 1
            ? String(localized: "Item deleted")
            : String(localized: "\(removed.count) items deleted")
        showToast(message, canUndo: true)
    }

    func undoDelete() {
        guard !undoBuffer.isEmpty else { return }
        let existing = Set(items.map { $0.id })
        var list = items + undoBuffer.filter { !existing.contains($0.id) }
        list.sort { $0.lastCopiedAt > $1.lastCopiedAt }
        items = list
        undoBuffer = []
        toast = nil
        scheduleSave()
    }

    /// Deletes everything except favorites (can be undone from the toast).
    func clearHistory() {
        delete(ids: Set(items.filter { !$0.isFavorite }.map { $0.id }))
    }

    // MARK: - Bulk actions (toolbar)

    func favoriteSelected() {
        let ids = Set(selectedVisibleItems.map { $0.id })
        guard !ids.isEmpty else { return }
        let makeFavorite = !items.filter { ids.contains($0.id) }.allSatisfy { $0.isFavorite }
        var list = items
        for index in list.indices where ids.contains(list[index].id) {
            list[index].isFavorite = makeFavorite
        }
        items = list
        pruneSelection()
        scheduleSave()
    }

    /// Copies the selected items as one text, oldest first, separated by new lines.
    func copySelected() {
        let selected = selectedVisibleItems
        guard !selected.isEmpty else { return }
        let combined = selected.reversed().map { $0.text }.joined(separator: "\n")
        writeToPasteboard(combined)
        let id = upsertAndPromote(combined)
        highlightedID = id
        selection.removeAll()
        showToast(selected.count == 1
            ? String(localized: "Copied")
            : String(localized: "Copied \(selected.count) items as one"))
    }

    /// Replaces the selected items with a single combined item.
    func mergeSelected() {
        let selected = selectedVisibleItems
        guard selected.count > 1 else { return }
        let combined = selected.reversed().map { $0.text }.joined(separator: "\n")
        let ids = Set(selected.map { $0.id })
        var list = items.filter { !ids.contains($0.id) }
        let merged = ClipItem(text: combined, createdAt: Date(), isFavorite: selected.contains { $0.isFavorite })
        list.insert(merged, at: 0)
        items = list
        if let currentItemID, ids.contains(currentItemID) { self.currentItemID = nil }
        selection.removeAll()
        highlightedID = merged.id
        scheduleSave()
        showToast(String(localized: "Merged \(selected.count) items"))
    }

    func deleteSelected() {
        delete(ids: Set(selectedVisibleItems.map { $0.id }))
    }

    // MARK: - Editor

    func beginEditing(_ item: ClipItem) {
        editor = EditorState(itemID: item.id, text: item.text)
    }

    func beginNewItem() {
        editor = EditorState(itemID: nil, text: "")
    }

    func commitEditor() {
        guard let state = editor else { return }
        guard !state.text.isEmpty else { return }
        if let id = state.itemID {
            if let index = items.firstIndex(where: { $0.id == id }) {
                items[index].updateText(state.text)
            }
        } else {
            let item = ClipItem(text: state.text)
            var list = items
            list.insert(item, at: 0)
            items = list
            highlightedID = item.id
        }
        editor = nil
        scheduleSave()
    }

    func cancelEditor() {
        editor = nil
    }

    // MARK: - Keyboard

    func moveHighlight(_ delta: Int) {
        let visible = visibleItems
        guard !visible.isEmpty else {
            highlightedID = nil
            return
        }
        if let highlightedID, let index = visible.firstIndex(where: { $0.id == highlightedID }) {
            let next = min(max(index + delta, 0), visible.count - 1)
            self.highlightedID = visible[next].id
        } else {
            highlightedID = visible.first?.id
        }
    }

    func resetHighlight() {
        highlightedID = visibleItems.first?.id
    }

    func copyHighlighted() {
        if let item = highlightedItem { copy(item, closeAfter: true) }
    }

    func copyVisible(at index: Int) {
        let visible = visibleItems
        guard visible.indices.contains(index) else { return }
        copy(visible[index], closeAfter: true)
    }

    func deleteHighlighted() {
        if let highlightedID { delete(ids: [highlightedID]) }
    }

    func toggleFavoriteHighlighted() {
        if let highlightedID { toggleFavorite(highlightedID) }
    }

    func editHighlighted() {
        if let item = highlightedItem { beginEditing(item) }
    }

    func requestSearchFocus() {
        focusSearchToken += 1
    }

    /// Resets transient UI state each time the popover opens.
    func prepareForShow() {
        searchText = ""
        editor = nil
        showSettings = false
        isRecordingShortcut = false
        if tab == .shortcuts { tab = .all }
        resetHighlight()
        refreshAccessState()
        requestSearchFocus()
    }

    func refreshAccessState() {
        pasteboardAccessDenied = monitor.accessDenied
    }

    private func pruneSelection() {
        guard !selection.isEmpty else { return }
        let visibleIDs = Set(visibleItems.map { $0.id })
        selection.formIntersection(visibleIDs)
    }

    // MARK: - Toasts

    func showToast(_ text: String, canUndo: Bool = false) {
        let message = ToastMessage(text: text, canUndo: canUndo)
        toast = message
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(canUndo ? 6 : 3))
            guard !Task.isCancelled, let self, self.toast?.id == message.id else { return }
            self.toast = nil
            if canUndo { self.undoBuffer = [] }
        }
    }

    // MARK: - Storage rules

    /// IDs that the given limits would delete. Favorites are never deleted.
    func retentionVictims(limit: Int?, maxAge: TimeInterval?) -> Set<UUID> {
        var victims = Set<UUID>()
        if let maxAge {
            let cutoff = Date().addingTimeInterval(-maxAge)
            for item in items where !item.isFavorite && item.lastCopiedAt < cutoff {
                victims.insert(item.id)
            }
        }
        if let limit {
            var kept = 0
            for item in items where !item.isFavorite && !victims.contains(item.id) {
                kept += 1
                if kept > limit { victims.insert(item.id) }
            }
        }
        return victims
    }

    func applyRetention(save: Bool = true) {
        let victims = retentionVictims(limit: prefs.effectiveHistoryLimit, maxAge: prefs.maxItemAge)
        guard !victims.isEmpty else { return }
        items.removeAll { victims.contains($0.id) }
        selection.subtract(victims)
        if let currentItemID, victims.contains(currentItemID) { self.currentItemID = nil }
        if let highlightedID, victims.contains(highlightedID) { resetHighlight() }
        if save { scheduleSave() }
    }

    // MARK: - Import / export

    func exportData() throws -> Data {
        try HistoryTransfer.exportData(items)
    }

    /// Adds items from a backup or text file. Returns how many new items were added.
    func importData(_ data: Data) throws -> Int {
        let clips = try HistoryTransfer.parse(data)
        var list = items
        var indexByText: [String: Int] = [:]
        for (index, item) in list.enumerated() where indexByText[item.text] == nil {
            indexByText[item.text] = index
        }
        var added = 0
        let now = Date()
        for clip in clips {
            if let index = indexByText[clip.text] {
                if clip.isFavorite { list[index].isFavorite = true }
                if let date = clip.lastCopiedAt, date > list[index].lastCopiedAt {
                    list[index].lastCopiedAt = date
                }
            } else {
                let created = clip.createdAt ?? clip.lastCopiedAt ?? now
                let item = ClipItem(text: clip.text, createdAt: created, lastCopiedAt: clip.lastCopiedAt ?? created, isFavorite: clip.isFavorite)
                indexByText[clip.text] = list.count
                list.append(item)
                added += 1
            }
        }
        list.sort { $0.lastCopiedAt > $1.lastCopiedAt }
        items = list
        applyRetention(save: false)
        resetHighlight()
        saveNow()
        return added
    }

    // MARK: - Persistence

    func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow(synchronously: Bool = false) {
        saveTask?.cancel()
        saveTask = nil
        persistence.save(items, synchronously: synchronously)
    }
}
