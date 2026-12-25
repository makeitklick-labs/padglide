import Foundation
import PadglideCore
import Testing
@testable import PadglideActions

private func config(right action: String) -> Config {
    let field = Field(action: ActionRef(id: ActionID(rawValue: action), parameter: .none))
    return Config(layers: [Layer(modifiers: .command, right: [field])])
}

/// Reports what the test tells it to, but only between `start()` and `stop()`.
private final class FakeMonitor: InputMonitoring {
    var onInput: ((EngineInput) -> Void)?
    var held: ModifierSet = []
    var startWorks = true
    var onStop: () -> Void = {}
    private(set) var isRunning = false
    private(set) var corrections: [ModifierSet] = []

    func start() -> Bool {
        guard startWorks else { return false }
        isRunning = true
        onInput?(.modifiers(held))
        return true
    }

    func stop() {
        isRunning = false
        onStop()
    }

    func correct(_ modifiers: ModifierSet) { corrections.append(modifiers) }

    func report(_ input: EngineInput) {
        if isRunning { onInput?(input) }
    }
}

/// What the system says about the held modifiers, as the two tables of macOS.
private final class FakeTables {
    var hardware: ModifierSet
    var session: ModifierSet
    private(set) var readings = 0

    init(_ held: ModifierSet) { (hardware, session) = (held, held) }

    func read() -> [ModifierSet] {
        readings += 1
        return [hardware, session]
    }
}

/// A session with everything around it recorded, and a finger at the right edge.
private final class Rig {
    let fakes = FakePorts()
    let feel = FakeFeel()
    let monitor = FakeMonitor()
    let session: GestureSession
    var feedback: [ActionFeedback] = []
    private var time: TimeInterval = 100

    init(_ config: Config, tables: FakeTables? = nil, lastFrame: TouchFrame? = nil) {
        session = GestureSession(
            config: config,
            aspectRatio: 1.6,
            runner: ActionRunner(ports: fakes.ports),
            suppressor: feel,
            haptics: feel,
            monitor: monitor,
            systemModifiers: tables.map { tables in { tables.read() } },
            lastFrame: lastFrame
        )
        monitor.onStop = { [feel] in feel.log.append("monitor stop") }
        session.start()
        feel.log = []
        session.onFeedback = { [unowned self] in feedback.append($0) }
    }

    /// The finger is at this height in the next frame; `nil` lifts it.
    func finger(at y: Double?) {
        time += 0.01
        session.handle(.frame(TouchFrame(time: time, touches: y.map { [Touch(id: 1, x: 0.95, y: $0)] } ?? [])))
    }

    func finger(atTop x: Double) {
        time += 0.01
        session.handle(.frame(TouchFrame(time: time, touches: [Touch(id: 1, x: x, y: 0.95)])))
    }

    func slide(from start: Double, to end: Double) {
        finger(at: nil)
        finger(at: start)
        for step in 1...10 {
            finger(at: start + (end - start) * Double(step) / 10)
        }
    }
}

@Test func inputsReachTheActions() {
    let rig = Rig(config(right: "volume"))
    rig.monitor.report(.modifiers(.command))
    rig.slide(from: 0.3, to: 0.5)
    rig.finger(at: nil)
    #expect(rig.fakes.log.first?.hasPrefix("volume ") == true)
    #expect(!rig.feedback.isEmpty)
    #expect(rig.feel.log.last == "release")
}

@Test func onlyFramesPinThePointer() {
    let rig = Rig(config(right: "volume"))
    rig.monitor.report(.modifiers(.command))
    rig.slide(from: 0.3, to: 0.5)
    rig.feel.log = []
    rig.finger(at: 0.5)
    #expect(rig.feel.log == ["pin"])
    rig.monitor.report(.mouseButton(isDown: false))
    #expect(rig.feel.log == ["pin"])
}

@Test func stopLetsGoOfEverything() {
    let rig = Rig(config(right: "switchApps"))
    rig.monitor.report(.modifiers(.command))
    rig.slide(from: 0.3, to: 0.6)
    #expect(rig.fakes.log.first == "hold ⌘")
    rig.feel.log = []
    rig.session.stop()
    #expect(rig.fakes.log.last == "release ⌘")
    // The monitor goes first, so that nothing arrives after the engine was told that no modifier is held.
    #expect(rig.feel.log == ["monitor stop", "release", "release", "disarm"])
}

/// Locking with ⌃⌘Q stops the session while the keys are down. Letting go of ⌃ first must not look like
/// a press of ⌘, although the engine was told that nothing is held.
@Test func releaseAfterStopStartsNothing() {
    let rig = Rig(config(right: "volume"))
    rig.monitor.report(.modifiers([.control, .command]))
    rig.monitor.report(.keyDown)
    rig.finger(at: nil)
    rig.finger(at: 0.3)
    rig.session.stop()
    rig.feel.log = []
    rig.finger(at: nil)
    rig.finger(at: 0.3)
    rig.monitor.report(.modifiers(.command))
    rig.finger(at: 0.4)
    rig.finger(at: 0.5)
    #expect(rig.feel.log.isEmpty)
    #expect(rig.fakes.log.isEmpty)
}

@Test func startAsksAnewForTheHeldModifiers() {
    let rig = Rig(config(right: "volume"))
    rig.monitor.report(.modifiers(.command))
    rig.session.stop()
    rig.slide(from: 0.3, to: 0.6)
    #expect(rig.fakes.log.isEmpty)

    rig.finger(at: nil)
    rig.monitor.held = .command
    #expect(rig.session.start())
    rig.slide(from: 0.3, to: 0.6)
    #expect(!rig.fakes.log.isEmpty)
}

@Test func startReportsThatTheMonitorCannotListen() {
    let rig = Rig(config(right: "volume"))
    rig.monitor.startWorks = false
    #expect(!rig.session.start())
}

@Test func newConfigAppliesToRecognitionAndActions() {
    let rig = Rig(config(right: "volume"))
    rig.monitor.report(.modifiers(.command))
    rig.session.config = config(right: "brightness")
    rig.slide(from: 0.3, to: 0.6)
    #expect(rig.fakes.log.first?.hasPrefix("display ") == true)

    rig.finger(at: nil)
    rig.fakes.log = []
    rig.session.config.isEnabled = false
    rig.slide(from: 0.3, to: 0.6)
    #expect(rig.fakes.log.isEmpty)
}

// MARK: What the system says about the modifiers

/// The release of ⌘ went unseen. Without the check, a finger on the edge would change the volume with no key held.
@Test func unseenReleaseIsNoticedWhenTheFingerLands() {
    let tables = FakeTables(.command)
    let rig = Rig(config(right: "volume"), tables: tables)
    rig.monitor.report(.modifiers(.command))
    tables.hardware = []
    tables.session = []
    var seen: [EngineActivity] = []
    rig.session.onActivity = { seen.append($0) }
    rig.slide(from: 0.3, to: 0.6)
    rig.finger(at: nil)
    #expect(rig.fakes.log.isEmpty)
    #expect(rig.feedback.isEmpty)
    #expect(rig.feel.log == ["arm", "disarm"])
    #expect(!seen.contains { if case .event(.began) = $0 { true } else { false } })
    #expect(rig.session.inputState.modifiers == [])
    #expect(rig.monitor.corrections == [[]])

    // The next time ⌘ is really held, everything is as usual.
    tables.hardware = .command
    rig.monitor.report(.modifiers(.command))
    rig.slide(from: 0.3, to: 0.6)
    #expect(!rig.fakes.log.isEmpty)
}

@Test func unseenReleaseBetweenLandingAndSlidingStartsNothing() {
    let tables = FakeTables(.command)
    let config = config(right: "volume")
    let rig = Rig(config, tables: tables)
    rig.monitor.report(.modifiers(.command))
    rig.finger(at: nil)
    rig.finger(at: 0.3)
    tables.hardware = []
    tables.session = []
    var seen: [EngineActivity] = []
    rig.session.onActivity = { seen.append($0) }
    for y in [0.4, 0.5, 0.6] { rig.finger(at: y) }
    #expect(rig.fakes.log.isEmpty)
    #expect(rig.feel.log == ["arm", "disarm"])
    #expect(rig.session.inputState.modifiers == [])
    #expect(seen.filter { if case .event = $0 { true } else { false } } == [.event(.disarmed)])
    #expect(seen.contains(.input(.modifiers([]))))
}

@Test func unseenReleaseBeforeTheLiftTriggersNoKey() {
    let play = Field(action: ActionRef(id: ActionID(rawValue: "playPause"), parameter: .none))
    let tables = FakeTables(.command)
    let rig = Rig(Config(layers: [Layer(modifiers: .command, top: [play])]), tables: tables)
    rig.monitor.report(.modifiers(.command))
    rig.finger(at: nil)
    rig.finger(atTop: 0.5)
    tables.hardware = []
    tables.session = []
    rig.finger(at: nil)
    #expect(rig.fakes.log.isEmpty)
    #expect(rig.feel.log == ["arm", "disarm"])
    #expect(rig.session.inputState.modifiers == [])
}

/// The app's own key presses leave their modifiers in the tables until the next key event.
@Test func leftoverOfAnotherModifierNeitherCancelsNorAdds() {
    let tables = FakeTables([.command, .control])
    let rig = Rig(config(right: "volume"), tables: tables)
    rig.monitor.report(.modifiers(.command))
    rig.slide(from: 0.3, to: 0.6)
    #expect(!rig.fakes.log.isEmpty)
    #expect(rig.feel.log.contains("engage"))
    #expect(rig.monitor.corrections.isEmpty)
    #expect(rig.session.inputState.modifiers == .command)
}

/// Nobody holds ⌃. Its layer must not be armed because ⌘ turned out to be up.
@Test func leftoverDoesNotArmItsOwnLayer() {
    func right(_ action: String) -> [Field] {
        [Field(action: ActionRef(id: ActionID(rawValue: action), parameter: .none))]
    }
    let layers = [
        Layer(modifiers: .command, right: right("volume")), Layer(modifiers: .control, right: right("brightness")),
    ]
    let rig = Rig(Config(layers: layers), tables: FakeTables(.control))
    rig.monitor.report(.modifiers(.command))
    rig.slide(from: 0.3, to: 0.6)
    #expect(rig.fakes.log.isEmpty)
    #expect(rig.feel.log == ["arm", "disarm"])
    #expect(rig.monitor.corrections == [[]])
    #expect(rig.session.inputState.modifiers == [])
}

/// What is left of a chord starts nothing, as with a release that was seen.
@Test func correctionKeepsWhatIsStillHeldAndStartsNothing() {
    func right(_ action: String) -> [Field] {
        [Field(action: ActionRef(id: ActionID(rawValue: action), parameter: .none))]
    }
    let layers = [
        Layer(modifiers: [.command, .shift], right: right("volume")),
        Layer(modifiers: .command, right: right("brightness")),
    ]
    let rig = Rig(Config(layers: layers), tables: FakeTables([.command, .control]))
    rig.monitor.report(.modifiers([.command, .shift]))
    rig.slide(from: 0.3, to: 0.6)
    #expect(rig.fakes.log.isEmpty)
    #expect(rig.monitor.corrections == [.command])
    #expect(rig.session.inputState.modifiers == .command)
}

@Test(arguments: [true, false]) func oneTableThatAgreesIsEnough(isHardware: Bool) {
    let tables = FakeTables([])
    if isHardware { tables.hardware = .command } else { tables.session = .command }
    let rig = Rig(config(right: "volume"), tables: tables)
    rig.monitor.report(.modifiers(.command))
    rig.slide(from: 0.3, to: 0.6)
    #expect(!rig.fakes.log.isEmpty)
    #expect(rig.feel.log.contains("engage"))
    #expect(rig.monitor.corrections.isEmpty)
}

@Test func systemThatAgreesChangesNothingAndIsNotAskedWithEveryFrame() {
    let tables = FakeTables(.command)
    let config = config(right: "volume")
    let (checked, unchecked) = (Rig(config, tables: tables), Rig(config))
    for rig in [checked, unchecked] {
        rig.monitor.report(.modifiers(.command))
        rig.slide(from: 0.3, to: 0.6)
        rig.finger(at: nil)
    }
    #expect(checked.fakes.log == unchecked.fakes.log)
    #expect(checked.feel.log == unchecked.feel.log)
    // Once when the finger landed and once when the slide was recognised.
    #expect(tables.readings == 2)
}

/// The press itself has just come from the system. Whether its tables already know of it at this moment is not
/// certain, so they are asked only when the finger moves.
@Test func pressWithARestingFingerIsCheckedWhenTheFingerSlides() {
    let tables = FakeTables([])
    let rig = Rig(config(right: "volume"), tables: tables)
    rig.finger(at: nil)
    rig.finger(at: 0.3)
    rig.monitor.report(.modifiers(.command))
    #expect(rig.feel.log == ["arm"])
    tables.hardware = .command
    rig.finger(at: 0.4)
    #expect(rig.feel.log.contains("engage"))
}

@Test func pressThatTheSystemNeverKnewOfStartsNothing() {
    let rig = Rig(config(right: "volume"), tables: FakeTables([]))
    rig.finger(at: nil)
    rig.finger(at: 0.3)
    rig.monitor.report(.modifiers(.command))
    for y in [0.4, 0.5, 0.6] { rig.finger(at: y) }
    #expect(rig.fakes.log.isEmpty)
    #expect(rig.feel.log == ["arm", "disarm"])
    #expect(rig.session.inputState.modifiers == [])
}

// MARK: The first finger

private func playConfig() -> Config {
    let play = Field(action: ActionRef(id: ActionID(rawValue: "playPause"), parameter: .none))
    return Config(layers: [Layer(modifiers: .command, top: [play])])
}

/// The touch source has sent its empty frame before the session was built, or none at all.
@Test(arguments: [TouchFrame(time: 50, touches: []), nil])
func firstTapOfANewSessionCounts(lastFrame: TouchFrame?) {
    let rig = Rig(playConfig(), lastFrame: lastFrame)
    rig.monitor.report(.modifiers(.command))
    rig.finger(atTop: 0.5)
    rig.finger(at: nil)
    #expect(rig.fakes.log == ["media playPause"])
}

/// Nobody knows since when it has been there.
@Test func fingerFromBeforeTheSessionDoesNotTap() {
    let rig = Rig(playConfig(), lastFrame: TouchFrame(time: 50, touches: [Touch(id: 1, x: 0.5, y: 0.95)]))
    rig.monitor.report(.modifiers(.command))
    rig.finger(atTop: 0.5)
    rig.finger(at: nil)
    #expect(rig.fakes.log.isEmpty)
    // The next one does.
    rig.finger(atTop: 0.5)
    rig.finger(at: nil)
    #expect(rig.fakes.log == ["media playPause"])
}

/// As after the screen was locked, if nobody touched the trackpad meanwhile.
@Test func firstTapAfterARestartCounts() {
    let rig = Rig(playConfig())
    rig.finger(at: nil)
    rig.session.stop()
    rig.monitor.held = .command
    #expect(rig.session.start())
    rig.finger(atTop: 0.5)
    rig.finger(at: nil)
    #expect(rig.fakes.log == ["media playPause"])
}

@Test func fingerThatRestsDuringARestartDoesNotTap() {
    let rig = Rig(playConfig())
    rig.finger(at: nil)
    rig.finger(atTop: 0.5)
    rig.session.stop()
    rig.monitor.held = .command
    #expect(rig.session.start())
    rig.finger(atTop: 0.5)
    rig.finger(at: nil)
    #expect(rig.fakes.log.isEmpty)
}

// MARK: Observing

@Test func observerSeesInputsAndEventsInTheOrderOfTheEngine() throws {
    let config = config(right: "volume")
    let id = config.layers[0].right[0].id
    let rig = Rig(config)
    var seen: [EngineActivity] = []
    rig.finger(at: nil)
    rig.session.onActivity = { seen.append($0) }
    rig.monitor.report(.modifiers(.command))
    rig.finger(at: 0.3)
    rig.finger(at: 0.4)
    rig.monitor.report(.keyDown)

    #expect(seen.count == 7)
    try #require(seen.count == 7)
    #expect(seen[0] == .input(.modifiers(.command)))
    guard case .input(.frame) = seen[1], case .input(.frame) = seen[3] else {
        Issue.record("The frames are not where they belong: \(seen)")
        return
    }
    #expect(seen[2] == .event(.armed))
    #expect(seen[4] == .event(.began(id)))
    #expect(seen[5...] == [.input(.keyDown), .event(.ended(id))])

    rig.session.onActivity = nil
    rig.finger(at: nil)
    #expect(seen.count == 7)
}

@Test func observerSeesHowStoppingEndsAGesture() {
    let config = config(right: "volume")
    let rig = Rig(config)
    rig.monitor.report(.modifiers(.command))
    rig.slide(from: 0.3, to: 0.5)
    var seen: [EngineActivity] = []
    rig.session.onActivity = { seen.append($0) }
    rig.session.stop()
    #expect(seen == [.event(.ended(config.layers[0].right[0].id)), .input(.modifiers([]))])
}

@Test func observingChangesNothing() {
    func outcome(isObserved: Bool) -> [[String]] {
        let rig = Rig(config(right: "volume"))
        if isObserved { rig.session.onActivity = { _ in } }
        rig.monitor.report(.modifiers(.command))
        rig.slide(from: 0.3, to: 0.6)
        rig.session.stop()
        return [rig.fakes.log, rig.feel.log, rig.feedback.map { "\($0)" }]
    }
    #expect(!outcome(isObserved: false).contains([]))
    #expect(outcome(isObserved: true) == outcome(isObserved: false))
}

/// Someone who starts to observe later has to learn what is already held.
@Test func sessionKnowsWhatIsHeld() {
    let rig = Rig(config(right: "volume"))
    rig.monitor.report(.modifiers(.command))
    rig.monitor.report(.mouseButton(isDown: true))
    rig.finger(at: 0.5)
    #expect(rig.session.inputState.modifiers == .command)
    #expect(rig.session.inputState.isButtonDown)
    #expect(rig.session.inputState.touches.count == 1)
    rig.session.stop()
    #expect(rig.session.inputState.modifiers == [])
}
