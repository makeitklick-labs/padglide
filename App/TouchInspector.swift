import AppKit
import Observation
import os
import PadglideCore
import SwiftUI

/// The window that shows what the trackpad reports and what the recognition makes of it.
@MainActor
final class TouchInspector: NSObject, NSWindowDelegate {
    let state: InspectorState
    /// Called when the window closes.
    var onClose: (() -> Void)?
    private(set) var isOpen = false
    private let window: NSWindow

    init(model: AppModel) {
        state = InspectorState(model: model)
        let content = NSHostingController(rootView: InspectorView(state: state))
        window = NSWindow(contentViewController: content)
        super.init()
        window.title = String(localized: "Touch Inspector")
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        // The window has no size of its own before it is shown, and would not end up in the centre.
        window.setContentSize(content.view.fittingSize)
        window.center()
    }

    func show() {
        isOpen = true
        window.bringToFront()
    }

    func windowWillClose(_ notification: Notification) {
        isOpen = false
        state.stopRecording()
        onClose?()
        NSApp.returnFocusAfterClosing()
    }
}

/// Follows the recognition for the window, and records the inputs.
///
/// Inputs arrive up to about a hundred times per second, on the thread that also recognises the gestures. So `note`
/// only remembers them. The views follow at a lower rate, and only where something has changed.
@MainActor @Observable
final class InspectorState {
    enum RecordingStatus: Equatable {
        case none
        case running(elapsed: Duration, inputCount: Int)
        case saving
        case saved(URL, wasCutOff: Bool)
        case failed
    }

    private static let refreshInterval = 1.0 / 30
    private nonisolated static let log = Logger(subsystem: AppInfo.bundleID, category: "inspector")
    /// Writing a long recording takes a while. One queue for all, so that quitting can wait for it.
    private static let savingQueue = DispatchQueue(label: "\(AppInfo.bundleID).recordings", qos: .userInitiated)

    let model: AppModel
    /// Width of the trackpad divided by its height.
    let aspectRatio: Double

    // What the views show.
    private(set) var touches: [Touch] = []
    private(set) var modifiers: ModifierSet = []
    private(set) var phase = GestureLog.Phase.idle
    private(set) var events: [GestureLog.Entry] = []
    private(set) var recordingStatus = RecordingStatus.none

    @ObservationIgnored private var gestureLog: GestureLog
    @ObservationIgnored private var isRefreshPending = false
    @ObservationIgnored private var recorder: InputRecorder?
    @ObservationIgnored private var recordingStart = Date.now
    @ObservationIgnored private var recordingTimer: Timer?
    @ObservationIgnored private let clock: () -> TimeInterval

    init(model: AppModel, clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.model = model
        self.clock = clock
        aspectRatio = model.trackpadAspectRatio
        gestureLog = GestureLog(input: model.inputState)
        refresh()
    }

    func note(_ activity: EngineActivity, at date: Date = .now) {
        if case let .input(input) = activity { recorder?.add(input, at: clock()) }
        gestureLog.note(activity, at: date)
        guard !isRefreshPending else { return }
        isRefreshPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.refreshInterval) { [weak self] in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    private func refresh() {
        isRefreshPending = false
        // Setting a property redraws the views that read it, even if the value is the same.
        if touches != gestureLog.input.touches { touches = gestureLog.input.touches }
        if modifiers != gestureLog.input.modifiers { modifiers = gestureLog.input.modifiers }
        if phase != gestureLog.phase { phase = gestureLog.phase }
        if events != gestureLog.entries { events = gestureLog.entries }
    }

    // MARK: Layout

    /// The layer of the held modifiers. While they have none, the first one.
    var layer: Layer {
        model.config.layer(for: modifiers) ?? model.config.layers[0]
    }

    /// Whether the modifiers of the layer in the picture are held.
    var isLayerActive: Bool { layer.modifiers == modifiers }

    /// The field in which a finger lies.
    var touchedField: (edge: PadEdge, index: Int, field: Field)? {
        let layer = layer
        return touches.lazy.compactMap { [model] touch in
            FieldLocator.field(atX: touch.x, y: touch.y, in: layer, edgeWidth: model.config.edgeWidth)
        }.first
    }

    // MARK: Recording

    func startRecording() {
        guard recorder == nil, recordingStatus != .saving else { return }
        // The keys as the session knows them now. It may have been built anew since the window was opened.
        let opening = InputState(keysOf: model.inputState, frame: gestureLog.input.frame)
        recorder = InputRecorder(aspectRatio: model.trackpadAspectRatio, opening: opening, at: clock())
        recordingStart = .now
        followRecording()
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.followRecording() }
        }
        RunLoop.main.add(timer, forMode: .common)
        recordingTimer = timer
    }

    private func followRecording() {
        guard let recorder else { return }
        let time = clock()
        guard !recorder.isOver(at: time) else { return stopRecording() }
        recordingStatus = .running(
            elapsed: .seconds(recorder.elapsed(at: time)), inputCount: recorder.recording.inputs.count
        )
    }

    /// Ends the recording, if there is one, and saves it.
    func stopRecording() {
        guard let recorder else { return }
        self.recorder = nil
        recordingTimer?.invalidate()
        recordingTimer = nil
        recordingStatus = .saving

        let (recording, start) = (recorder.recording, recordingStart)
        let wasCutOff = recorder.isOver(at: clock())
        let store = RecordingStore(
            directory: AppInfo.recordingsDirectory
        )
        Self.savingQueue.async { [weak self] in
            let status: RecordingStatus
            do {
                status = .saved(try store.save(recording, startedAt: start), wasCutOff: wasCutOff)
            } catch {
                Self.log.error("Saving a recording failed: \(error)")
                status = .failed
            }
            DispatchQueue.main.async { self?.recordingStatus = status }
        }
    }

    /// Returns when everything is on disk. For quitting.
    func finishRecording() {
        stopRecording()
        Self.savingQueue.sync {}
    }
}

// MARK: - Views

struct InspectorView: View {
    let state: InspectorState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PadMap(state: state)
            InputRows(state: state)
            EventRows(state: state)
            RecordingBar(state: state)
        }
        .font(.system(size: 13))
        .padding(16)
        .frame(width: 440)
    }
}

/// The trackpad in its real proportions, with the fields where the engine looks for them, and the fingers.
private struct PadMap: View {
    let state: InspectorState

    var body: some View {
        ZStack {
            PadFields(state: state)
            InspectorFingers(state: state)
        }
        .aspectRatio(state.aspectRatio, contentMode: .fit)
        .padSurface()
    }
}

/// Apart from the fingers, so that it is not drawn anew whenever one moves.
private struct PadFields: View {
    let state: InspectorState

    var body: some View {
        let layer = state.layer
        GeometryReader { proxy in
            ForEach(PadEdge.allCases, id: \.self) { edge in
                ForEach(Array(layer[edge].enumerated()), id: \.element.id) { index, field in
                    let frame = state.frame(of: edge, index: index, in: proxy.size)
                    // As in the popover, and only if the edge is wide enough.
                    let showsTitle = edge.isHorizontal && layer[edge].count <= 4 && frame.height >= 36
                    TileFace(field: field, edge: edge, showsTitle: showsTitle)
                        .placed(at: frame)
                }
            }
            KeyCaps(modifiers: layer.modifiers)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .opacity(state.isLayerActive ? 1 : 0.5)
        .accessibilityHidden(true)
    }
}

private struct InspectorFingers: View {
    private static let diameter = 24.0

    let state: InspectorState

    var body: some View {
        GeometryReader { proxy in
            if let (edge, index, _) = state.touchedField {
                RoundedRectangle(cornerRadius: Design.tileRadius, style: .continuous)
                    .strokeBorder(Color.accentColor, lineWidth: 2.5)
                    .placed(at: state.frame(of: edge, index: index, in: proxy.size))
            }
            ForEach(state.touches, id: \.id) { touch in
                FingerDot()
                    .frame(width: Self.diameter, height: Self.diameter)
                    .position(x: touch.x * proxy.size.width, y: (1 - touch.y) * proxy.size.height)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Trackpad"))
        .accessibilityValue(Text("\(state.touches.count) fingers"))
    }
}

private extension InspectorState {
    /// Where a field lies in a picture of this size, whose origin is at the top left.
    func frame(of edge: PadEdge, index: Int, in size: CGSize) -> CGRect {
        FieldLocator.frame(of: edge, index: index, in: layer, edgeWidth: model.config.edgeWidth, size: size)
    }
}

private struct InputRows: View {
    let state: InspectorState

    var body: some View {
        VStack(spacing: 0) {
            CardRow(note: state.model.isAccessibilityGranted ? nil : """
            Without the Accessibility permission, held keys are not seen and no gesture is recognized.
            """) {
                Text("Held modifier keys")
                Spacer()
                value(Text(verbatim: state.modifiers.isEmpty ? "—" : state.modifiers.symbols))
            }
            .accessibilityElement(children: .combine)
            Divider()
            CardRow {
                Text("Field under the finger")
                Spacer()
                value(Text(verbatim: state.touchedField?.field.action.fullTitle ?? "—"))
            }
            .accessibilityElement(children: .combine)
            Divider()
            CardRow {
                Text("Recognition")
                Spacer()
                value(Text(phase))
            }
            .accessibilityElement(children: .combine)
        }
        .card()
    }

    private func value(_ text: Text) -> some View {
        text.foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
    }

    private var phase: LocalizedStringKey {
        switch state.phase {
        case .idle: "Not armed"
        case .armed: "Armed"
        case .running: "Gesture running"
        }
    }
}

/// Always as high as with all events, so that the window keeps its size.
private struct EventRows: View {
    private static let rowHeight = 18.0

    let state: InspectorState

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Last events")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(state.events) { entry in
                    HStack(spacing: 10) {
                        Text(entry.date, format: .dateTime.hour().minute().second())
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 84, alignment: .leading)
                        Text(kind(of: entry.event))
                            .frame(width: 110, alignment: .leading)
                        if let id = entry.event.fieldID {
                            Text(verbatim: title(of: id)).lineLimit(1).truncationMode(.middle)
                        }
                    }
                    .frame(height: Self.rowHeight)
                    .accessibilityElement(children: .combine)
                }
            }
            .font(.system(size: 12))
            .frame(maxWidth: .infinity, minHeight: Self.rowHeight * 10, alignment: .topLeading)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .card()
        }
    }

    private func title(of id: UUID) -> String {
        state.model.config.field(id)?.field.action.fullTitle ?? String(id.uuidString.prefix(8))
    }

    private func kind(of event: GestureEvent) -> LocalizedStringKey {
        switch event {
        case .armed: "Armed"
        case .disarmed: "Disarmed"
        case .began: "Began"
        case .slide: "Slide"
        case .fire: "Triggered"
        case .ended: "Ended"
        }
    }
}

private extension GestureEvent {
    var fieldID: UUID? {
        switch self {
        case .armed, .disarmed: nil
        case let .began(id), let .slide(id, _), let .fire(id), let .ended(id): id
        }
    }
}

private struct RecordingBar: View {
    let state: InspectorState

    var body: some View {
        HStack(spacing: 10) {
            if case .running = state.recordingStatus {
                Button("Stop", systemImage: "stop.fill", action: state.stopRecording)
                    .accessibilityLabel(Text("Stop the recording"))
            } else {
                Button("Record", systemImage: "record.circle", action: state.startRecording)
                    .accessibilityLabel(Text("Record the inputs"))
                    .disabled(state.recordingStatus == .saving)
            }
            status
        }
        // Room for the longest message, so that the window keeps its size.
        .frame(height: 48)
    }

    @ViewBuilder private var status: some View {
        switch state.recordingStatus {
        case .none:
            EmptyView()
        case let .running(elapsed, inputCount):
            Text(elapsed, format: .time(pattern: .minuteSecond))
                .monospacedDigit()
            Text("\(inputCount) inputs")
                .monospacedDigit()
                .foregroundStyle(.secondary)
        case .saving:
            Text("Saving…")
                .foregroundStyle(.secondary)
        case let .saved(file, wasCutOff):
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: file.lastPathComponent)
                    .font(.system(size: 12))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .textSelection(.enabled)
                if wasCutOff {
                    Text("Stopped after ten minutes and saved.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([file]) }
        case .failed:
            Label("The recording could not be saved.", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        }
    }
}
