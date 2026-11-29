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
            Rectangle().fill(Theme.hairline).frame(height: 1)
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
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous))
        .glassSurface(radius: Theme.Radius.panel)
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
            .padding(.trailing, Theme.Space.m)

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
                .font(Theme.Typography.count)
                .foregroundStyle(Color.secondary)
                .contentTransition(.numericText())
                .animation(Theme.Motion.hover, value: selectedCount)
                .padding(.trailing, 6)

            IconButton(systemName: "plus", size: 17, help: "Add an item") {
                model.beginNewItem()
            }
        }
        .padding(.horizontal, Theme.Space.m)
        .padding(.vertical, Theme.Space.toolbarVertical)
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
                .padding(.trailing, Theme.Space.xs)

                Button {
                    model.copy(item)
                } label: {
                    HStack(spacing: 14) {
                        TimeBadge(isCurrent: isCurrent, date: item.lastCopiedAt, now: now)
                        Text(item.preview)
                            .font(Theme.Typography.body)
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
                    .font(Theme.Typography.count)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
                    .frame(width: Theme.Size.countColumn, alignment: .leading)
                    .help("Characters")
            }
            .padding(.horizontal, Theme.Space.m)
            .padding(.vertical, Theme.Space.rowVertical)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous)
                    .fill(rowBackground)
                    .padding(.horizontal, Theme.Space.xs)
                    .padding(.vertical, 1)
            )

            if showsDivider {
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)
                    .padding(.horizontal, Theme.Space.m)
                    .opacity(isHighlighted ? 0 : 1)
            }
        }
        .onHover { hovering = $0 }
        .animation(Theme.Motion.hover, value: hovering)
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
        let label = Text(isCurrent ? String(localized: "COPIED") : RelativeTime.badge(for: date, now: now))
            .font(isCurrent ? Theme.Typography.pill : Theme.Typography.badge)
            .tracking(0.8)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(width: Theme.Size.badge.width, height: Theme.Size.badge.height)
        if isCurrent {
            label
                .foregroundStyle(Color.white)
                .glassSurface(in: Capsule(), tint: Theme.accent)
        } else {
            label
                .foregroundStyle(Color.secondary)
                .background(Capsule().fill(Theme.quietBadgeFill))
        }
    }
}

struct EmptyStateView: View {
    enum Kind { case history, favorites, search, paused }
    let kind: Kind

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 34, weight: .light))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Theme.accent)
            Text(title)
                .font(Theme.Typography.section)
            Text(message)
                .font(Theme.Typography.secondary)
                .foregroundStyle(Color.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 340)
        }
        .padding(Theme.Space.xl)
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
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Theme.warning)
            Text("Clipboard access is blocked. Allow Clipboard Tool in System Settings › Privacy & Security › Paste from Other Apps.")
                .font(Theme.Typography.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button("Open Settings") {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security") {
                    openURL(url)
                }
            }
            .themedButton(.secondary)
        }
        .padding(10)
        .background(Theme.warning.opacity(0.1))
    }
}
