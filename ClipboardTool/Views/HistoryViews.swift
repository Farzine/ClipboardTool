import SwiftUI

/// Bordered panel with the bulk-action toolbar and the list of items.
struct HistoryPanel: View {
    @ObservedObject var model: AppModel
    let isPaused: Bool

    var body: some View {
        let visible = model.visibleItems
        let selectedCount = visible.reduce(0) { $0 + (model.selection.contains($1.id) ? 1 : 0) }

        VStack(spacing: 0) {
            BulkToolbar(model: model, visibleCount: visible.count, selectedCount: selectedCount)
            Divider()
            if model.pasteboardAccessDenied {
                AccessDeniedBanner()
                Divider()
            }
            if visible.isEmpty {
                EmptyStateView(kind: emptyKind)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                itemList(visible)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Theme.subtleFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var emptyKind: EmptyStateView.Kind {
        if !model.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .search }
        if model.tab == .favorites { return .favorites }
        if isPaused { return .paused }
        return .history
    }

    private func itemList(_ visible: [ClipItem]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                TimelineView(.everyMinute) { context in
                    LazyVStack(spacing: 0) {
                        ForEach(Array(visible.enumerated()), id: \.element.id) { index, item in
                            HistoryRowView(
                                item: item,
                                now: context.date,
                                isCurrent: item.id == model.currentItemID,
                                isSelected: model.selection.contains(item.id),
                                isHighlighted: item.id == model.highlightedID,
                                showsDivider: index < visible.count - 1,
                                model: model
                            )
                            .id(item.id)
                        }
                    }
                }
            }
            .onChange(of: model.highlightedID) { _, newValue in
                guard let newValue else { return }
                proxy.scrollTo(newValue)
            }
        }
    }
}

/// Select-all checkbox, bulk actions, selection count and the "+" button.
struct BulkToolbar: View {
    let model: AppModel
    let visibleCount: Int
    let selectedCount: Int

    var body: some View {
        HStack(spacing: 2) {
            CheckboxView(state: checkState) {
                model.toggleSelectAll()
            }
            .help("Select all")
            .padding(.trailing, 12)

            IconButton(systemName: "star", help: "Add or remove selected from favorites", isEnabled: selectedCount > 0) {
                model.favoriteSelected()
            }
            IconButton(systemName: "doc.on.doc", help: "Copy selected as one item", isEnabled: selectedCount > 0) {
                model.copySelected()
            }
            IconButton(systemName: "arrow.triangle.merge", help: "Merge selected into one item", isEnabled: selectedCount > 1) {
                model.mergeSelected()
            }
            IconButton(systemName: "trash", help: "Delete selected", isEnabled: selectedCount > 0) {
                model.deleteSelected()
            }

            Spacer()

            Text("\(selectedCount) of \(visibleCount) selected")
                .font(.system(size: 13.5))
                .monospacedDigit()
                .foregroundStyle(Color.secondary)
                .padding(.trailing, 6)

            IconButton(systemName: "plus", size: 17, help: "Add an item") {
                model.beginNewItem()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var checkState: CheckState {
        if selectedCount == 0 { return .off }
        return selectedCount == visibleCount ? .on : .mixed
    }
}

/// One history entry.
struct HistoryRowView: View {
    let item: ClipItem
    let now: Date
    let isCurrent: Bool
    let isSelected: Bool
    let isHighlighted: Bool
    let showsDivider: Bool
    let model: AppModel
    @State var hovering = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                CheckboxView(state: isSelected ? .on : .off) {
                    model.toggleSelection(item.id)
                }
                .padding(.trailing, 4)

                Button {
                    model.copy(item)
                } label: {
                    HStack(spacing: 14) {
                        TimeBadge(isCurrent: isCurrent, date: item.lastCopiedAt, now: now)
                        Text(item.preview)
                            .font(.system(size: 13.5))
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(item.tooltip)

                IconButton(
                    systemName: item.isFavorite ? "star.fill" : "star",
                    tint: item.isFavorite ? Color.yellow : nil,
                    help: favoriteHelp
                ) {
                    model.toggleFavorite(item.id)
                }
                IconButton(systemName: "trash", help: "Delete") {
                    model.delete(ids: [item.id])
                }
                IconButton(systemName: "square.and.pencil", help: "Edit") {
                    model.beginEditing(item)
                }
                Text(String(item.characterCount))
                    .font(.system(size: 13))
                    .monospacedDigit()
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
                    .frame(width: 48, alignment: .leading)
                    .help("Characters")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(rowBackground)

            if showsDivider {
                Divider()
            }
        }
        .onHover { hovering = $0 }
        .contextMenu {
            Button("Copy") { model.copy(item) }
            Button("Edit…") { model.beginEditing(item) }
            Button(favoriteHelp) { model.toggleFavorite(item.id) }
            Divider()
            Button("Delete") { model.delete(ids: [item.id]) }
        }
    }

    private var favoriteHelp: LocalizedStringKey {
        item.isFavorite ? "Remove from favorites" : "Add to favorites"
    }

    private var rowBackground: Color {
        if isHighlighted { return Theme.highlightFill }
        if isSelected { return Theme.selectedFill }
        if hovering { return Theme.hoverFill }
        return Color.clear
    }
}

/// "COPIED" or "42M AGO" pill.
struct TimeBadge: View {
    let isCurrent: Bool
    let date: Date
    let now: Date

    var body: some View {
        Text(isCurrent ? String(localized: "COPIED") : RelativeTime.badge(for: date, now: now))
            .font(.system(size: 11, weight: .bold))
            .tracking(0.8)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .foregroundStyle(isCurrent ? Color.white : Color.primary.opacity(0.85))
            .frame(width: 100, height: 24)
            .background(Capsule().fill(isCurrent ? Theme.accent : Theme.badgeFill))
    }
}

struct EmptyStateView: View {
    enum Kind { case history, favorites, search, paused }
    let kind: Kind

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(Theme.accent.opacity(0.85))
            Text(title)
                .font(.system(size: 15, weight: .semibold))
            Text(message)
                .font(.system(size: 12.5))
                .foregroundStyle(Color.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 340)
        }
        .padding(24)
    }

    private var icon: String {
        switch kind {
        case .history: return "doc.on.clipboard"
        case .favorites: return "star"
        case .search: return "magnifyingglass"
        case .paused: return "pause.circle"
        }
    }

    private var title: LocalizedStringKey {
        switch kind {
        case .history: return "No items yet"
        case .favorites: return "No favorites yet"
        case .search: return "No matches"
        case .paused: return "Capturing is paused"
        }
    }

    private var message: LocalizedStringKey {
        switch kind {
        case .history: return "Copy some text in any app and it will show up here."
        case .favorites: return "Click the star on an item to keep it here. Favorites are never deleted automatically."
        case .search: return "Try a different search."
        case .paused: return "Turn on the switch at the top to start saving what you copy."
        }
    }
}

/// Shown when the user has denied this app access to the clipboard (macOS 15.4+ privacy setting).
struct AccessDeniedBanner: View {
    @Environment(\.openURL) var openURL

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.orange)
            Text("Clipboard access is blocked. Allow Clipboard Tool in System Settings › Privacy & Security › Paste from Other Apps.")
                .font(.system(size: 12))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button("Open Settings") {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security") {
                    openURL(url)
                }
            }
            .buttonStyle(AccentButtonStyle(kind: .secondary))
        }
        .padding(10)
        .background(Color.orange.opacity(0.1))
    }
}
