import PadglideCore

/// The way from the inputs to the actions: what the engine recognises goes to the coordinator.
/// Built when the app may listen to the keys, and dropped when it no longer may. Used on the main thread.
public final class GestureSession {
    /// Applies from the next input on. A running gesture that no longer fits ends with that input.
    public var config: Config {
        didSet {
            engine.config = config
            coordinator.config = config
        }
    }

    public var onFeedback: ((ActionFeedback) -> Void)? {
        get { coordinator.onFeedback }
        set { coordinator.onFeedback = newValue }
    }

    /// Hears of everything that goes into the engine and comes out of it. Must return quickly: it is called before
    /// the actions run.
    public var onActivity: ((EngineActivity) -> Void)?

    /// What the inputs so far amount to, for observers that come later.
    public private(set) var inputState = InputState()

    private let engine: GestureEngine
    private let coordinator: GestureCoordinator
    private let monitor: InputMonitoring
    private let systemModifiers: (() -> [ModifierSet])?

    /// `aspectRatio` is that of the running touch source, whose frames go to `handle(_:)`.
    /// The inputs of the monitor arrive by themselves.
    ///
    /// `systemModifiers` asks the system which modifiers are held, one answer per source it can be asked for, the
    /// most trustworthy first. With it, a gesture goes on only if one answer contains the modifiers that the inputs
    /// made believe in. Without it, the inputs are believed. `lastFrame` is the last one of the touch source
    /// before the session was built, `nil` if none has come yet.
    public init(
        config: Config,
        aspectRatio: Double,
        runner: ActionRunner,
        suppressor: PointerSuppressing,
        haptics: HapticPerforming?,
        monitor: InputMonitoring,
        systemModifiers: (() -> [ModifierSet])? = nil,
        lastFrame: TouchFrame? = nil
    ) {
        self.config = config
        self.monitor = monitor
        self.systemModifiers = systemModifiers
        if let lastFrame { inputState.apply(.frame(lastFrame)) }
        engine = GestureEngine(config: config, aspectRatio: aspectRatio)
        coordinator = GestureCoordinator(config: config, runner: runner, suppressor: suppressor, haptics: haptics)
        monitor.onInput = { [weak self] in self?.handle($0) }
    }

    /// Starts to listen, or starts over and asks anew which modifiers are held.
    /// Returns `false` if the monitor cannot listen.
    @discardableResult
    public func start() -> Bool {
        monitor.stop()
        guard monitor.start() else { return false }
        // An engine that has seen no frame yet takes the first finger for one that was there before, and such a
        // finger never taps. Trackpads are silent while nothing lies on them, so the engine has to be told.
        if inputState.touches.isEmpty {
            handle(.frame(TouchFrame(time: inputState.frame?.time ?? 0, touches: [])))
        }
        return true
    }

    public func handle(_ input: EngineInput) {
        let isFrame = if case .frame = input { true } else { false }
        let events = recognise(input)
        // A press of a modifier that arms has just come from the system. Everything else rests on what was
        // reported at some time before, and a release may have gone unseen since.
        guard isFrame, let claim = events.firstIndex(where: \.needsModifiers), let held = correctedModifiers else {
            return pass(on: events, frameArrived: isFrame)
        }
        if case .began = events[claim] {
            pass(on: events[..<claim] + [.disarmed], frameArrived: isFrame)
        } else {
            pass(on: events, frameArrived: isFrame)
        }
        monitor.correct(held)
        // The engine ends what it began, but nobody has heard of the beginning.
        let consequences = recognise(.modifiers(held)).filter { if case .ended = $0 { false } else { true } }
        pass(on: consequences, frameArrived: false)
    }

    private func recognise(_ input: EngineInput) -> [GestureEvent] {
        inputState.apply(input)
        onActivity?(.input(input))
        return engine.handle(input)
    }

    /// What is left of the modifiers that the engine believes in, if no answer of the system contains all of them.
    /// Otherwise `nil`. Never adds one: an answer may hold leftovers of the app's own key presses, and those must
    /// not arm a layer.
    private var correctedModifiers: ModifierSet? {
        let believed = inputState.modifiers
        guard let answers = systemModifiers?(), !answers.contains(where: { $0.isSuperset(of: believed) }) else {
            return nil
        }
        return believed.intersection(answers.first ?? [])
    }

    /// Ends what is running and lets go of the pointer and of held keys, for when input stops: quit, sleep,
    /// lock screen, lost permission. No modifier counts as held until `start()`.
    ///
    /// The monitor has to stop first. It reports differences to what it saw last, so the release of one of
    /// two held modifiers would look like the press of the other to an engine that knows of none.
    public func stop() {
        monitor.stop()
        pass(on: engine.reset(), frameArrived: false)
        coordinator.cancel()
        handle(.modifiers([]))
    }

    private func pass(on events: [GestureEvent], frameArrived: Bool) {
        if let onActivity { events.forEach { onActivity(.event($0)) } }
        coordinator.handle(events, frameArrived: frameArrived)
    }
}

private extension GestureEvent {
    /// Whether it comes only while the modifiers of a layer are held.
    var needsModifiers: Bool {
        switch self {
        case .armed, .began: true
        case .disarmed, .slide, .fire, .ended: false
        }
    }
}
