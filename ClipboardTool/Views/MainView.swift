import StoreKit
import SwiftUI

/// The popover content: header, search, tabs, history list and footer.
struct MainView: View {
    static let width: CGFloat = 640
    static let height: CGFloat = 600

    @ObservedObject var model: AppModel
    @ObservedObject var prefs: Preferences
    @FocusState var searchFocused: Bool
    @Environment(\.requestReview) var requestReview
    @Environment(\.openURL) var openURL

    init(model: AppModel, prefs: Preferences) {
        self.model = model
        self.prefs = prefs
    }

    var body: some View {
        ZStack {
            VStack(spacing: 14) {
                header
                controlsRow
                Group {
                    if model.tab == .shortcuts {
                        ShortcutsView(model: model, prefs: prefs)
                    } else {
                        HistoryPanel(model: model, isPaused: !prefs.captureEnabled)
                    }
                }
                .frame(maxHeight: .infinity)
                footer
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            if model.showSettings {
                OverlayContainer(onDismiss: { model.showSettings = false }) {
                    SettingsView(model: model, prefs: prefs)
                }
            }

            if model.editor != nil {
                OverlayContainer(onDismiss: { model.cancelEditor() }) {
                    EditorView(model: model)
                }
            }

            if let toast = model.toast {
                VStack {
                    Spacer()
                    ToastView(toast: toast, onUndo: { model.undoDelete() })
                        .padding(.bottom, 54)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(width: Self.width, height: Self.height)
        .tint(Theme.accent)
        .animation(.easeOut(duration: 0.15), value: model.showSettings)
        .animation(.easeOut(duration: 0.15), value: model.editor != nil)
        .animation(.easeOut(duration: 0.2), value: model.toast)
        .onChange(of: model.focusSearchToken) { _, _ in
            focusSearch()
        }
        .onAppear {
            focusSearch()
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            Text(verbatim: AppInfo.name)
                .font(.system(size: 18, weight: .bold))
            if !prefs.captureEnabled {
                Text("Paused")
                    .font(.system(size: 11, weight: .bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .foregroundStyle(Color.orange)
                    .background(Capsule().fill(Color.orange.opacity(0.18)))
            }
            Spacer()
            Button {
                model.showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 34, height: 30)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Theme.accent.opacity(0.14))
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Settings")

            Divider()
                .frame(height: 22)

            Toggle("Capture", isOn: $prefs.captureEnabled)
                .toggleStyle(.switch)
                .labelsHidden()
                .help(captureHelp)
        }
    }

    private var captureHelp: LocalizedStringKey {
        prefs.captureEnabled ? "Capturing is on. Click to pause." : "Capturing is paused. Click to resume."
    }

    // MARK: - Search and tabs

    private var controlsRow: some View {
        HStack(spacing: 12) {
            searchField
            Spacer(minLength: 8)
            HStack(spacing: 2) {
                SegmentButton(title: "All", systemImage: "list.clipboard", isSelected: model.tab == .all) {
                    model.tab = .all
                }
                SegmentButton(title: "Favorites", systemImage: "star", isSelected: model.tab == .favorites) {
                    model.tab = .favorites
                }
                Divider()
                    .frame(height: 20)
                    .padding(.horizontal, 2)
                SegmentButton(title: "Shortcuts", systemImage: "keyboard", isSelected: model.tab == .shortcuts) {
                    model.tab = .shortcuts
                }
            }
            .padding(4)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Theme.segmentFill)
            )
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.secondary)
            TextField("Search history", text: $model.searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .focused($searchFocused)
            if !model.searchText.isEmpty {
                Button {
                    model.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.secondary)
                }
                .buttonStyle(.plain)
                .help("Clear search")
            }
        }
        .padding(.horizontal, 10)
        .frame(width: 250, height: 34)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.fieldFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(searchFocused ? Theme.accent : Theme.border, lineWidth: searchFocused ? 1.5 : 1)
        )
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            Button {
                if let url = AppInfo.feedbackURL { openURL(url) }
            } label: {
                Text("Suggest a feature")
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.accent)

            Spacer()

            Text(verbatim: "v\(AppInfo.version)")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)

            Spacer()

            Button {
                if let url = AppInfo.reviewURL {
                    openURL(url)
                } else {
                    requestReview()
                }
            } label: {
                HStack(spacing: 5) {
                    Text("Rate us")
                    Image(systemName: "star.fill")
                        .foregroundStyle(Color.yellow)
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.accent)
        }
        .font(.system(size: 14, weight: .medium))
        .padding(.horizontal, 4)
    }

    private func focusSearch() {
        // Wait a moment so the popover window is key before moving focus.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(60))
            searchFocused = true
        }
    }
}
