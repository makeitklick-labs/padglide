import AppKit
import Observation
import PadglideCore
import SwiftUI

/// Records a keyboard shortcut: a click starts, the next key together with a modifier key is taken, Escape cancels.
struct ShortcutRecorder: View {
    @Binding var combo: KeyCombo?
    let model: AppModel
    @State private var recording = Recording()

    var body: some View {
        Button {
            if recording.isRunning { recording.stop() } else { recording.start(model: model) { combo = $0 } }
        } label: {
            label
                .font(.system(size: 15, weight: .medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .card()
        .overlay {
            if recording.isRunning {
                RoundedRectangle(cornerRadius: Design.cardRadius, style: .continuous)
                    .strokeBorder(Color.accentColor, lineWidth: 2)
            }
        }
        .onDisappear(perform: recording.stop)
        // Closing the window does not make the views disappear.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { _ in recording.stop() }
        // Keys no longer arrive then, and nothing would end the recording.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            recording.stop()
        }
    }

    private var label: Text {
        if recording.isRunning { return Text("Press the shortcut…").foregroundStyle(Color.accentColor) }
        if let combo { return Text(verbatim: combo.name) }
        return Text("Click to record").foregroundStyle(.secondary)
    }
}

/// Reads the keyboard while it runs. The popover stays open meanwhile.
@MainActor @Observable
private final class Recording {
    private(set) var isRunning = false
    @ObservationIgnored private var monitor: Any?
    @ObservationIgnored private var model: AppModel?

    func start(model: AppModel, onRecord: @escaping (KeyCombo) -> Void) {
        guard !isRunning else { return }
        isRunning = true
        self.model = model
        model.keepsPopoverOpen = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            let modifiers = ModifierSet(event.modifierFlags)
            if !modifiers.isEmpty {
                stop()
                onRecord(KeyCombo(keyCode: event.keyCode, modifiers: modifiers))
            } else if event.keyCode == 53 {
                stop()
            }
            // Keys without a modifier key are not taken, but must not do anything else either.
            return nil
        }
    }

    func stop() {
        guard isRunning else { return }
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
        isRunning = false
        model?.keepsPopoverOpen = false
        model = nil
    }
}

private extension ModifierSet {
    init(_ flags: NSEvent.ModifierFlags) {
        self = []
        if flags.contains(.command) { insert(.command) }
        if flags.contains(.option) { insert(.option) }
        if flags.contains(.control) { insert(.control) }
        if flags.contains(.shift) { insert(.shift) }
    }
}
