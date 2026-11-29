import SwiftUI

/// The popover content: header, search, tabs, history list and footer.
struct MainView: View {
    static let width: CGFloat = 640
    static let height: CGFloat = 600

    @ObservedObject var model: AppModel
    @ObservedObject var prefs: Preferences
    @FocusState var searchFocused: Bool
    @Namespace private var segmentNamespace
    @Environment(\.accessibilityReduceMotion) var reduceMotion
#if compiler(>=6.0)
    @Environment(\.appearsActive) var appearsActive
#else
    // Older SDKs (before macOS 15) don't have appearsActive.
    @Environment(\.controlActiveState) var controlActiveState
    private var appearsActive: Bool { controlActiveState == .key }
#endif

    init(model: AppModel, prefs: Preferences) {
        self.model = model
        self.prefs = prefs
    }

    var body: some View {
        ZStack {
            VStack(spacing: Theme.Space.section) {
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
            .padding(.horizontal, Theme.Space.l)
            .padding(.top, Theme.Space.popoverTop)
            .padding(.bottom, Theme.Space.popoverBottom)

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
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(width: Self.width, height: Self.height)
        .tint(Theme.accent)
        .animation(Theme.Motion.fade, value: model.showSettings)
        .animation(Theme.Motion.fade, value: model.editor != nil)
        .animation(reduceMotion ? Theme.Motion.fade : Theme.Motion.toast, value: model.toast)
        .onChange(of: model.focusSearchToken) { _, _ in
            focusSearch()
        }
        .onAppear {
            focusSearch()
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: Theme.Space.m) {
            Text(verbatim: AppInfo.name)
                .font(Theme.Typography.title)
            if !prefs.captureEnabled {
                Text("Paused")
                    .font(Theme.Typography.pill)
                    .padding(.horizontal, Theme.Space.s)
                    .padding(.vertical, 3)
                    .foregroundStyle(Theme.warningText)
                    .background(Capsule().fill(Theme.warning.opacity(0.18)))
                    .transition(.opacity)
            }
            Spacer()
            Button {
                model.showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 16, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 34, height: 30)
                    .glassSurface(radius: Theme.Radius.control, tint: Theme.accent.opacity(0.14), interactive: true)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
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
        GlassGroup {
            HStack(spacing: Theme.Space.m) {
                searchField
                Spacer(minLength: Theme.Space.s)
                HStack(spacing: Theme.Space.hairline) {
                    SegmentButton(title: "All", systemImage: "list.clipboard", isSelected: model.tab == .all,
                                  namespace: segmentNamespace) {
                        model.tab = .all
                    }
                    SegmentButton(title: "Favorites", systemImage: "star", isSelected: model.tab == .favorites,
                                  namespace: segmentNamespace) {
                        model.tab = .favorites
                    }
                    Divider()
                        .frame(height: 20)
                        .padding(.horizontal, Theme.Space.hairline)
                    SegmentButton(title: "Shortcuts", systemImage: "keyboard", isSelected: model.tab == .shortcuts,
                                  namespace: segmentNamespace) {
                        model.tab = .shortcuts
                    }
                }
                .padding(Theme.Space.xs)
                .glassSurface(radius: Theme.Radius.segment)
                .animation(reduceMotion ? nil : Theme.Motion.snappy, value: model.tab)
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: Theme.Space.s) {
            Image(systemName: "magnifyingglass")
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(searchGlows ? Theme.accent : Color.secondary)
            TextField("Search history", text: $model.searchText)
                .textFieldStyle(.plain)
                .font(Theme.Typography.field)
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
        .frame(width: Theme.Size.searchWidth, height: Theme.Size.control)
        .glassSurface(radius: Theme.Radius.control)
        .overlay {
            if searchGlows {
                GlowRing(radius: Theme.Radius.control)
                    .transition(.opacity)
            }
        }
        .animation(Theme.Motion.fade, value: searchGlows)
    }

    /// The glow shows only while the search field has focus in the key popover.
    private var searchGlows: Bool {
        searchFocused && appearsActive
    }

    // MARK: - Footer

    private var footer: some View {
        Text(verbatim: "v\(AppInfo.version)")
            .font(Theme.Typography.caption)
            .monospacedDigit()
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity, minHeight: 18)
    }

    private func focusSearch() {
        // Wait a moment so the popover window is key before moving focus.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(60))
            searchFocused = true
        }
    }
}
