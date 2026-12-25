import Observation
import PadglideActions
import PadglideCore
import SwiftUI

/// What the trackpad reports right now, for the pictures that show it: the fingers, the held keys, the field that is
/// being slid on, the last tap and what the last action reported.
///
/// Inputs arrive up to about a hundred times per second. So `note` only remembers them, and the views follow at the
/// rate of the screen, and only where something has changed.
@MainActor @Observable
final class LiveInput {
    private static let refreshInterval = 1.0 / 60
    /// As long as the on-screen display stays.
    private static let feedbackTime = Duration.seconds(1.2)

    let model: AppModel

    private(set) var touches: [Touch] = []
    private(set) var modifiers: ModifierSet = []
    private(set) var slidingField: UUID?
    private(set) var lastTap: LiveGesture.Tap?
    /// `.none` again a moment after the last report.
    private(set) var feedback = ActionFeedback.none

    @ObservationIgnored private var gesture = LiveGesture()
    @ObservationIgnored private var isRefreshPending = false
    @ObservationIgnored private var observation: UUID?
    @ObservationIgnored private var forgetting: Task<Void, Never>?

    init(model: AppModel) {
        self.model = model
    }

    /// Follows the trackpad from now on. Whoever shows the picture calls this when it appears.
    func start() {
        guard observation == nil else { return }
        gesture = LiveGesture(input: model.inputState)
        refresh()
        observation = model.observe(
            activity: { [weak self] in self?.note($0) }, feedback: { [weak self] in self?.note($0) }
        )
    }

    func stop() {
        guard let observation else { return }
        model.stopObserving(observation)
        self.observation = nil
        show(LiveGesture(), feedback: .none)
    }

    /// Shows a state as it is. For `start` and `stop`, and for the pictures of the views.
    func show(_ gesture: LiveGesture, feedback: ActionFeedback) {
        forgetting?.cancel()
        self.gesture = gesture
        self.feedback = feedback
        refresh()
    }

    /// The level of the slider that is being slid on, if its action reports one.
    var level: Double? {
        if slidingField != nil, case let .level(_, value) = feedback { value } else { nil }
    }

    private func note(_ activity: EngineActivity) {
        gesture.note(activity)
        guard !isRefreshPending else { return }
        isRefreshPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.refreshInterval) { [weak self] in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    private func note(_ feedback: ActionFeedback) {
        guard feedback != .none else { return }
        if self.feedback != feedback { self.feedback = feedback }
        forgetting?.cancel()
        forgetting = Task { [weak self] in
            try? await Task.sleep(for: Self.feedbackTime)
            guard !Task.isCancelled else { return }
            self?.feedback = .none
        }
    }

    private func refresh() {
        isRefreshPending = false
        // Setting a property redraws the views that read it, even if the value is the same.
        if touches != gesture.input.touches { touches = gesture.input.touches }
        if modifiers != gesture.input.modifiers { modifiers = gesture.input.modifiers }
        if slidingField != gesture.slidingField { slidingField = gesture.slidingField }
        if lastTap != gesture.lastTap { lastTap = gesture.lastTap }
    }
}
