import AppKit
import Observation
import PadglideCore
import PadglideInput
import SwiftUI

/// The parts of the settings window.
enum SettingsPane: String, CaseIterable, Identifiable {
    case general, layout, permissions, inspector, about

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .general: "General"
        case .layout: "Layout"
        case .permissions: "Permissions"
        case .inspector: "Touch Inspector"
        case .about: "About"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape.fill"
        case .layout: "square.grid.3x3.fill"
        case .permissions: "hand.raised.fill"
        case .inspector: "hand.point.up.left.fill"
        case .about: "info"
        }
    }

    var tint: Color {
        switch self {
        case .general: .gray
        case .layout: .teal
        case .permissions: .green
        case .inspector: .indigo
        case .about: .blue
        }
    }
}

/// What is open in the settings window, and what the user starts there.
@MainActor @Observable
final class SettingsState {
    enum FileProblem {
        case exportFailed, importFailed
    }

    let model: AppModel
    var pane = SettingsPane.general
    /// The question whether the user really wants to reset is open.
    var asksForReset = false
    private(set) var fileProblem: FileProblem?

    init(model: AppModel) {
        self.model = model
    }

    /// Forgets the question and the message. Called when the window closes.
    func leave() {
        asksForReset = false
        fileProblem = nil
    }

    func reset() {
        leave()
        model.resetToStandard()
    }

    // MARK: Files

    func exportConfig() {
        guard beginDialog() else { return }
        PathDialog.saveJSON(named: ConfigStore.exportFileName(on: .now)) { [self] url in
            endDialog()
            guard let url else { return }
            do { try model.exportConfig(to: url) } catch { fileProblem = .exportFailed }
        }
    }

    func importConfig() {
        guard beginDialog() else { return }
        PathDialog.openJSON { [self] url in
            endDialog()
            guard let url else { return }
            do { try model.importConfig(from: url) } catch { fileProblem = .importFailed }
        }
    }

    /// Returns `false` if another dialog is open already.
    private func beginDialog() -> Bool {
        guard !model.keepsPopoverOpen else { return false }
        fileProblem = nil
        model.keepsPopoverOpen = true
        return true
    }

    private func endDialog() {
        model.keepsPopoverOpen = false
    }
}

/// The window with everything that is set once: what applies to the whole app, the files of the layout,
/// the permissions.
@MainActor
final class SettingsWindow: NSObject, NSWindowDelegate {
    let state: SettingsState
    private let window: NSWindow

    init(model: AppModel) {
        state = SettingsState(model: model)
        let content = NSHostingController(rootView: SettingsView(state: state))
        window = NSWindow(contentViewController: content)
        super.init()
        window.title = String(localized: "\(AppInfo.name) Settings")
        // The content reaches below the title bar, so that the list of parts can stand beside the window's buttons.
        window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.delegate = self
        // The window has no size of its own before it is shown, and would not end up in the centre.
        window.setContentSize(content.view.fittingSize)
        window.center()
    }

    func show(_ pane: SettingsPane) {
        state.pane = pane
        window.bringToFront()
    }

    func windowWillClose(_ notification: Notification) {
        state.leave()
        NSApp.returnFocusAfterClosing()
    }
}

// MARK: - Views

struct SettingsView: View {
    @Bindable var state: SettingsState
    @Environment(\.rendersPreview) private var rendersPreview
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    /// The marker of the selected part glides from one row to the other.
    @Namespace private var selection
    /// How often each part was chosen: its symbol hops every time.
    @State private var hops: [SettingsPane: Int] = [:]

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            // One above the other: the part that leaves fades where it stands, the new one comes in from below.
            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(state.pane.title)
                        .font(.system(size: 20, weight: .semibold))
                        .padding(.horizontal, 22)
                        .padding(.top, 20)
                        .accessibilityAddTraits(.isHeader)
                    pane
                }
                .id(state.pane)
                // The old part is gone before the new one is there to be read, so that the two do not show
                // through each other.
                .transition(.asymmetric(
                    insertion: reducesMotion
                        ? .opacity
                        : .opacity.combined(with: .offset(y: 12)).animation(.smooth(duration: 0.3).delay(0.1)),
                    removal: reducesMotion ? .opacity : .opacity.animation(.easeOut(duration: 0.12))
                ))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .clipped()
        }
        .frame(width: 680, height: 430)
        // While a file dialog is open, only that counts.
        .disabled(state.model.keepsPopoverOpen)
        // The user may come back from System Settings, where login items can be changed as well.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            state.model.refreshLoginItem()
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(SettingsPane.allCases) { pane in
                let isSelected = pane == state.pane
                Button { select(pane) } label: {
                    HStack(spacing: 8) {
                        SymbolBadge(symbol: pane.symbol, tint: pane.tint, size: 22)
                            .symbolEffect(.bounce, value: hops[pane, default: 0])
                        Text(pane.title)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color.primary.opacity(0.11))
                                .matchedGeometryEffect(id: "selection", in: selection)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .font(.system(size: 13))
        // Room for the window's buttons.
        .padding(.top, 44)
        .padding(8)
        .frame(width: 196)
        .frame(maxHeight: .infinity)
        .background { sidebarSurface }
        .padding(8)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }

    private func select(_ pane: SettingsPane) {
        guard pane != state.pane else { return }
        hops[pane, default: 0] += 1
        withAnimation(.stepping(reducesMotion)) { state.pane = pane }
    }

    /// The list floats on glass, as the sidebars of the system do.
    @ViewBuilder private var sidebarSurface: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        if rendersPreview {
            shape.fill(Color.tile)
        } else {
            Color.clear.glassEffect(.regular, in: shape)
        }
    }

    @ViewBuilder private var pane: some View {
        switch state.pane {
        case .general: GeneralPane(model: state.model)
        case .layout: LayoutPane(state: state)
        case .permissions: PermissionsPane(model: state.model)
        case .inspector: InspectorPane(model: state.model)
        case .about: AboutPane()
        }
    }
}

private struct GeneralPane: View {
    @Bindable var model: AppModel

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $model.config.isEnabled) {
                    Text("Gestures")
                    Text("Off pauses every layer. The symbol in the menu bar is grey meanwhile.")
                }
            }
            Section {
                Toggle(isOn: $model.launchAtLogin) {
                    Text("Start at login")
                    Text("\(AppInfo.name) is ready as soon as you sign in.")
                }
                if model.couldNotChangeLoginItem {
                    Label(
                        "This could not be changed. You can check it in System Settings under “Login Items”.",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .foregroundStyle(.orange)
                }
                LabeledContent {
                    Slider(value: $model.config.edgeWidth, in: Thresholds.standard.edgeWidthRange) {
                        Text("Edge width")
                    }
                    .labelsHidden()
                    .frame(width: 150)
                    .accessibilityValue(edgeWidth)
                    edgeWidth
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 40, alignment: .trailing)
                        .accessibilityHidden(true)
                } label: {
                    Text("Edge width")
                    Text("How far in from the edge of the trackpad a field reaches.")
                }
            }
            Section {
                Toggle(isOn: $model.config.showsHUD) {
                    Text("On-screen display")
                    Text("Shows the level while you slide, and the name of a key you tap.")
                }
                Toggle(isOn: $model.config.hapticsEnabled) {
                    Text("Trackpad haptics")
                    Text("A tick for every tap and for every step of a slider.")
                }
            }
        }
        .formStyle(.grouped)
    }

    private var edgeWidth: Text {
        Text(model.config.edgeWidth, format: .percent.precision(.fractionLength(0)))
    }
}

private struct LayoutPane: View {
    @Bindable var state: SettingsState

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    HStack(spacing: 8) {
                        Button("Export…", action: state.exportConfig)
                        Button("Import…", action: state.importConfig)
                    }
                    .fixedSize()
                } label: {
                    Text("Layers and fields")
                    Text("As a file, for a second Mac or as a backup. Importing replaces your layers and the edge width.")
                }
                if let fileNote {
                    Label(fileNote, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }
            Section {
                LabeledContent {
                    Button("Reset…") { state.asksForReset = true }
                } label: {
                    Text("Standard setup")
                    Text("Everything as it was at the first start.")
                }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Reset to the standard setup?", isPresented: $state.asksForReset) {
            Button("Reset", role: .destructive, action: state.reset)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your layers, fields and settings are replaced. This cannot be undone.")
        }
    }

    private var fileNote: LocalizedStringKey? {
        switch state.fileProblem {
        case .exportFailed: "The layout could not be exported."
        case .importFailed: "This file cannot be used as a layout. Nothing was changed."
        case nil: nil
        }
    }
}

private struct PermissionsPane: View {
    let model: AppModel

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    Button("Open System Settings…") {
                        // Also puts the app on the list there.
                        Permissions.requestAccessibility()
                        Permissions.openAccessibilitySettings()
                    }
                } label: {
                    Text("Accessibility")
                    PermissionState(isGranted: model.isAccessibilityGranted)
                }
                Text("""
                With this permission, \(AppInfo.name) notices held modifier keys, keeps the pointer still during a \
                gesture and presses keys for you. Nothing you type is stored or sent.
                """)
                .font(.callout)
                .foregroundStyle(.secondary)
            }
            Section {
                LabeledContent {} label: {
                    Text("Automation")
                    Text("Asked for only by “Position in the Track”, the first time you slide on it while Music or Spotify is running.")
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// A dot and a word.
struct PermissionState: View {
    let isGranted: Bool
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        HStack(spacing: 5) {
            StatusDot(color: isGranted ? .green : .orange)
            Text(isGranted ? "Granted" : "Missing")
                .contentTransition(.opacity)
        }
        // The permission may arrive while the window is open.
        .animation(.stepping(reducesMotion), value: isGranted)
        .accessibilityElement(children: .combine)
    }
}

private struct InspectorPane: View {
    let model: AppModel

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    Button("Open…", action: model.openTouchInspector)
                        .accessibilityLabel(Text("Open the touch inspector"))
                } label: {
                    Text("Touch Inspector")
                    Text("""
                    A window that shows every finger, the field under it, the held keys and what the recognition \
                    makes of it. Helps when a gesture does not behave as expected.
                    """)
                }
                LabeledContent {
                    Button("Show in Finder") { NSWorkspace.shared.open(AppInfo.recordingsDirectory) }
                        .disabled(!FileManager.default.fileExists(
                            atPath: AppInfo.recordingsDirectory.path(percentEncoded: false)
                        ))
                } label: {
                    Text("Recordings")
                    Text("""
                    The inspector can record a session to a file: finger positions, modifier keys and the \
                    trackpad button. Nothing you type.
                    """)
                }
            }
        }
        .formStyle(.grouped)
    }
}

extension AppInfo {
    static var recordingsDirectory: URL {
        supportDirectory.appending(path: "Recordings", directoryHint: .isDirectory)
    }
}

private struct AboutPane: View {
    /// A click on the hand makes it hop.
    @State private var hops = 0

    var body: some View {
        Staged { isShown in
            VStack(spacing: 6) {
                // The same hand as in the menu bar, the popover and the welcome window.
                SymbolCircle(symbol: AppInfo.symbol, hops: hops)
                    .onTapGesture { hops += 1 }
                    .padding(.bottom, 12)
                    .pops(in: isShown)
                Text(verbatim: AppInfo.name)
                    .font(.system(size: 24, weight: .semibold))
                    .rises(in: isShown, order: 1)
                Text("Version \(AppInfo.version)")
                    .foregroundStyle(.secondary)
                    .rises(in: isShown, order: 2)
                Text("Sliders and keys on the edges of your trackpad.")
                    .padding(.top, 6)
                    .rises(in: isShown, order: 3)
                HStack(spacing: 14) {
                    Link("Source code on GitHub", destination: AppInfo.repositoryURL)
                    Text("MIT License").foregroundStyle(.secondary)
                }
                .padding(.top, 14)
                .rises(in: isShown, order: 4)
            }
        }
        .font(.system(size: 13))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 30)
    }
}
