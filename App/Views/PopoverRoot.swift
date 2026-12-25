import PadglideCore
import PadglideInput
import SwiftUI

/// What opens below the menu bar symbol: the layers and the picture of the trackpad. Everything that is set once
/// lies in the settings window.
struct PopoverRoot: View {
    @Bindable private var model: AppModel
    @Bindable private var gestures: GesturesState
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isMoreOpen = false

    init(gestures: GesturesState) {
        self.gestures = gestures
        model = gestures.model
    }

    var body: some View {
        let isPicking = gestures.picker != nil
        // The fields stay where they are while the action list is open, only out of sight, and the list takes
        // exactly their room. So the popover keeps its size: a window that follows with a size of its own in the
        // middle of the slide is what made the change stutter.
        main
            .padding(14)
            .offset(x: isPicking ? -Design.popoverWidth : 0)
            .opacity(isPicking ? 0 : 1)
            // Also keeps the key that removes a field from working behind the list.
            .disabled(isPicking)
            .accessibilityHidden(isPicking)
            .overlay {
                if isPicking {
                    ActionPicker(state: gestures)
                        .padding(14)
                        // The action list comes in from the right, and the rest makes way to the left.
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .frame(width: Design.popoverWidth)
            .clipped()
            .onChange(of: reducesMotion, initial: true) { gestures.reducesMotion = reducesMotion }
    }

    private var main: some View {
        VStack(spacing: 12) {
            head
            if model.gestureStatus == .permissionMissing { permissionNotice }
            if let problem { Notice(symbol: "exclamationmark.triangle.fill") { Text(problem) } }
            if model.gestureStatus == .paused { pausedNotice }
            if hasConfigNotice { configNotice }
            if model.couldNotSave { saveNotice }
            GesturesTab(state: gestures)
            foot
        }
    }

    /// Only the symbol of the app. What is wrong, if anything, stands below it.
    private var head: some View {
        Image(systemName: AppInfo.symbol)
            .font(.system(size: 22, weight: .medium))
            .foregroundStyle(model.gestureStatus == .active ? .primary : .tertiary)
            .frame(height: 28)
            .accessibilityLabel(Text(verbatim: AppInfo.name))
            .accessibilityAddTraits(.isHeader)
    }

    /// What keeps the gestures from working and is not the user's to switch on.
    private var problem: LocalizedStringKey? {
        switch model.gestureStatus {
        case .notListening: "The modifier keys cannot be read"
        case .noTrackpad: "No trackpad found, or it reports no fingers"
        case .active, .paused, .permissionMissing: nil
        }
    }

    private var foot: some View {
        HStack(spacing: 10) {
            Button { model.openSettings() } label: {
                RoundSymbol(symbol: "gearshape")
            }
            .buttonStyle(.plain)
            .help(Text("Settings…"))
            .accessibilityLabel(Text("Settings…"))
            // Not a system menu: in the popover that needed two clicks, and it looked like nothing else here.
            Button { isMoreOpen = true } label: {
                RoundSymbol(symbol: "ellipsis")
            }
            .buttonStyle(.plain)
            .help(Text("More"))
            .accessibilityLabel(Text("More"))
            .popover(isPresented: $isMoreOpen, arrowEdge: .bottom) {
                MoreMenu(model: model) { isMoreOpen = false }
            }
        }
    }

    // MARK: Notices

    private var permissionNotice: some View {
        Notice(symbol: "hand.raised.fill") {
            Text("Accessibility permission needed").fontWeight(.semibold)
            Text("Without it, \(AppInfo.name) sees no held keys and no gesture does anything.")
            Button("Open System Settings…") {
                // Also puts the app on the list there.
                Permissions.requestAccessibility()
                Permissions.openAccessibilitySettings()
            }
            .padding(.top, 4)
        }
    }

    private var pausedNotice: some View {
        Notice(symbol: "pause.circle.fill") {
            Text("Gestures are paused.")
            Button("Resume Gestures") { model.config.isEnabled = true }
                .padding(.top, 4)
        }
    }

    private var hasConfigNotice: Bool {
        model.wasConfigRecovered || model.removedFields > 0 || model.removedLayers > 0
    }

    private var saveNotice: some View {
        Notice(symbol: "exclamationmark.triangle.fill", onDismiss: model.dismissSaveNotice) {
            Text("The configuration could not be saved. Changes only last until the app quits.")
        }
    }

    private var configNotice: some View {
        Notice(symbol: "exclamationmark.triangle.fill", onDismiss: model.dismissConfigNotice) {
            if model.wasConfigRecovered {
                Text("The configuration file could not be used. It was set aside, and the standard setup applies.")
            }
            if model.removedFields > 0 {
                Text("\(model.removedFields) fields could not be used and were left out.")
            }
            if model.removedLayers > 0 {
                Text("\(model.removedLayers) layers could not be used and were left out.")
            }
        }
    }
}

/// What the button with the three dots offers, in a popover like the one of a layer.
struct MoreMenu: View {
    @Bindable var model: AppModel
    let close: () -> Void

    var body: some View {
        VStack(spacing: 2) {
            row(model.config.isEnabled ? "Pause Gestures" : "Resume Gestures",
                model.config.isEnabled ? "pause.fill" : "play.fill") { model.config.isEnabled.toggle() }
            Divider().padding(.vertical, 3)
            row("Touch Inspector…", "hand.point.up.left", model.openTouchInspector)
            row("Show Welcome…", "sparkles", model.openWelcome)
            Divider().padding(.vertical, 3)
            row("Quit \(AppInfo.name)", "power") { NSApp.terminate(nil) }
        }
        .padding(6)
        .frame(width: 210)
    }

    /// Closes the menu before it acts, so that a window it opens does not find it still there.
    private func row(_ title: LocalizedStringKey, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        MoreRow(title: title, symbol: symbol) {
            close()
            action()
        }
    }
}

private struct MoreRow: View {
    let title: LocalizedStringKey
    let symbol: String
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .medium))
                    .frame(width: 16)
                Text(title)
                Spacer(minLength: 0)
            }
            .font(.system(size: 13))
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .foregroundStyle(isHovered ? .white : .primary)
            .background(
                Color.accentColor.opacity(isHovered ? 1 : 0), in: RoundedRectangle(cornerRadius: 7, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

extension AppInfo {
    static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
}

/// A card that tells the user about something that needs attention.
private struct Notice<Content: View>: View {
    let symbol: String
    var onDismiss: (() -> Void)?
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 4) {
                content
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let onDismiss {
                Button(action: onDismiss) {
                    Label("Dismiss", systemImage: "xmark").labelStyle(.iconOnly)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
        }
        .font(.system(size: 12))
        .padding(12)
        .card()
    }
}
