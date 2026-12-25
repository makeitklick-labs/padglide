import Foundation
import PadglideCore

/// Connects what the engine recognised to the actions, the pointer, the haptics and the on-screen feedback.
/// Used on the main thread.
public final class GestureCoordinator {
    /// What was looked up when a gesture began. A later change of `config` does not touch it,
    /// so that a slide ends with the very action it began with.
    private struct Gesture {
        let field: Field
        let isHorizontal: Bool
        /// `nil` for a key.
        var accumulator: SliderAccumulator?
        var wasAtLimit = false
    }

    public var config: Config
    public var onFeedback: ((ActionFeedback) -> Void)?

    private let runner: ActionRunner
    private let suppressor: PointerSuppressing
    private let haptics: HapticPerforming?
    private var gesture: Gesture?

    public init(config: Config, runner: ActionRunner, suppressor: PointerSuppressing, haptics: HapticPerforming?) {
        self.config = config
        self.runner = runner
        self.suppressor = suppressor
        self.haptics = haptics
    }

    /// Takes the events of one input. `frameArrived` says that the input was a frame of the trackpad.
    public func handle(_ events: [GestureEvent], frameArrived: Bool) {
        for event in events {
            handle(event)
        }
        if frameArrived, gesture != nil {
            suppressor.pin()
            runner.catchUp()
        }
    }

    /// Stops at once, for when no `ended` will come or cannot be waited for: quit, sleep, lost permission.
    public func cancel() {
        finishGesture()
        suppressor.disarm()
    }

    private func handle(_ event: GestureEvent) {
        switch event {
        case .armed:
            suppressor.arm()
        case .disarmed:
            suppressor.disarm()
        case let .began(id):
            begin(id)
        case let .slide(id, delta):
            slide(id, by: delta)
        case let .fire(id):
            fire(id)
        case .ended:
            finishGesture()
        }
    }

    private func begin(_ id: UUID) {
        guard let (_, edge, _, field) = config.field(id) else { return }
        var accumulator: SliderAccumulator?
        if case let .slider(style) = ActionCatalog.descriptor(field.action.id)?.kind {
            // Before `engage()` on purpose: engaging first would keep an active tap on, and with it all pointer events
            // waiting, while this may wait for AppleScript.
            runner.beginSlide(field.action)
            accumulator = SliderAccumulator(
                style: style,
                sensitivity: field.sensitivity,
                isInverted: field.isInverted,
                stepDistance: Thresholds.standard.stepDistance
            )
        }
        gesture = Gesture(field: field, isHorizontal: edge.isHorizontal, accumulator: accumulator)
        suppressor.engage()
    }

    private func slide(_ id: UUID, by delta: Double) {
        guard let current = gesture, current.field.id == id,
              let output = gesture?.accumulator?.add(delta)
        else { return }
        let feedback = runner.slide(current.field.action, output, horizontal: current.isHorizontal)
        switch output {
        case let .steps(count):
            confirm(feedback, ticks: abs(count))
        case .value:
            if runner.didHitLimit, !current.wasAtLimit { confirm(feedback, ticks: 1) }
            gesture?.wasAtLimit = runner.didHitLimit
        }
        show(feedback)
    }

    private func fire(_ id: UUID) {
        guard let current = gesture, current.field.id == id else { return }
        let feedback = runner.perform(current.field.action)
        confirm(feedback, ticks: 1)
        show(feedback)
        suppressor.swallowClicks(for: Thresholds.standard.clickSwallowWindow)
    }

    private func finishGesture() {
        if let gesture, gesture.accumulator != nil {
            runner.endSlide(gesture.field.action)
        }
        gesture = nil
        suppressor.release()
    }

    /// A tick says that something happened, so there is none for an action that could not work.
    private func confirm(_ feedback: ActionFeedback, ticks count: Int) {
        if case .unavailable = feedback { return }
        guard config.hapticsEnabled, let haptics else { return }
        for _ in 0..<count {
            haptics.tick()
        }
    }

    private func show(_ feedback: ActionFeedback) {
        guard config.showsHUD, feedback != .none else { return }
        onFeedback?(feedback)
    }
}
