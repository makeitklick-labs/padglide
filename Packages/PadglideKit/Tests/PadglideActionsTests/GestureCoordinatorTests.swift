import Foundation
import PadglideCore
import Testing
@testable import PadglideActions

/// Suppressor and haptics in one, so that the order of their calls is one list:
/// `arm`, `disarm`, `engage`, `pin`, `release`, `swallow <seconds>`, `tick`.
final class FakeFeel: PointerSuppressing, HapticPerforming {
    var log: [String] = []

    func arm() { log.append("arm") }
    func disarm() { log.append("disarm") }
    func engage() { log.append("engage") }
    func pin() { log.append("pin") }
    func release() { log.append("release") }
    func swallowClicks(for seconds: TimeInterval) { log.append("swallow \(seconds)") }
    func tick() { log.append("tick") }

    var ticks: Int { log.filter { $0 == "tick" }.count }
}

private func field(_ id: String, sensitivity: Double = 1, isInverted: Bool = false) -> Field {
    Field(
        action: ActionRef(id: ActionID(rawValue: id), parameter: .none),
        sensitivity: sensitivity,
        isInverted: isInverted
    )
}

private func config(top: [Field] = [], right: [Field] = []) -> Config {
    Config(layers: [Layer(modifiers: .command, top: top, right: right)])
}

/// A coordinator with everything around it recorded.
private final class Rig {
    let fakes = FakePorts()
    let feel = FakeFeel()
    let coordinator: GestureCoordinator
    var feedback: [ActionFeedback] = []

    /// Without a clock of its own, a second passes between any two readings of the time.
    init(_ config: Config, haptics: Bool = true, clock: (() -> TimeInterval)? = nil) {
        var seconds: TimeInterval = 1000
        let passing: () -> TimeInterval = {
            seconds += 1
            return seconds
        }
        coordinator = GestureCoordinator(
            config: config,
            runner: ActionRunner(ports: fakes.ports, clock: clock ?? passing),
            suppressor: feel,
            haptics: haptics ? feel : nil
        )
        coordinator.onFeedback = { [unowned self] in feedback.append($0) }
    }

    func handle(_ events: GestureEvent..., frameArrived: Bool = false) {
        coordinator.handle(events, frameArrived: frameArrived)
    }
}

@Test func slideEngagesPinsAndReleases() {
    let volume = field("volume")
    let rig = Rig(config(right: [volume]))
    rig.handle(.armed, frameArrived: true)
    rig.handle(.began(volume.id), frameArrived: true)
    // Several events of one frame pin once.
    rig.handle(.slide(volume.id, delta: 0.1), .slide(volume.id, delta: 0.1), frameArrived: true)
    rig.handle(.slide(volume.id, delta: 0.1))
    rig.handle(.ended(volume.id), frameArrived: true)
    rig.handle(frameArrived: true)
    #expect(rig.feel.log == ["arm", "engage", "pin", "pin", "release"])
    #expect(rig.fakes.log == ["volume 0.60", "volume 0.70", "volume 0.80"])
    #expect(rig.feedback.count == 3)
}

/// The trackpad sends frames while the finger rests, and each one is a chance to write what was held back.
@Test func frameWithoutMovementLetsTheRunnerCatchUp() {
    let volume = field("volume")
    var now: TimeInterval = 1000
    let rig = Rig(config(right: [volume]), clock: { now })
    rig.handle(.armed, .began(volume.id), frameArrived: true)
    rig.handle(.slide(volume.id, delta: 0.1), frameArrived: true)
    now += 0.008
    rig.handle(.slide(volume.id, delta: 0.1), frameArrived: true)
    #expect(rig.fakes.log == ["volume 0.60"])
    now += 0.03
    rig.handle(frameArrived: true)
    #expect(rig.fakes.log == ["volume 0.60", "volume 0.70"])
}

@Test func sensitivityAndInversionOfTheFieldApply() {
    let volume = field("volume", sensitivity: 2, isInverted: true)
    let rig = Rig(config(right: [volume]))
    rig.handle(.armed, .began(volume.id), .slide(volume.id, delta: 0.1))
    #expect(rig.fakes.log == ["volume 0.30"])
}

@Test func tapSwallowsClick() {
    let play = field("playPause")
    let rig = Rig(config(top: [play]))
    rig.handle(.armed)
    rig.handle(.began(play.id), .fire(play.id), .ended(play.id), frameArrived: true)
    #expect(rig.feel.log == ["arm", "engage", "tick", "swallow 0.35", "release"])
    #expect(rig.fakes.log == ["media playPause"])
    #expect(rig.feedback == [.label(symbol: "playpause.fill", titleKey: "action.playPause")])
}

@Test func unavailableTapSwallowsClickWithoutTick() {
    let mute = field("mute")
    let rig = Rig(config(top: [mute]))
    rig.fakes.audio.isMuted = nil
    rig.handle(.armed, .began(mute.id), .fire(mute.id), .ended(mute.id))
    #expect(rig.feel.log == ["arm", "engage", "swallow 0.35", "release"])
    #expect(rig.feedback.count == 1)
}

@Test(arguments: [true, false])
func horizontalEdgePassesHorizontalTrue(isTop: Bool) {
    let scroll = field("scroll")
    let rig = Rig(isTop ? config(top: [scroll]) : config(right: [scroll]))
    rig.handle(.armed, .began(scroll.id), .slide(scroll.id, delta: 0.1))
    #expect(rig.fakes.log == [isTop ? "scroll -200 0" : "scroll 0 200"])
    // Scrolling has nothing to show.
    #expect(rig.feedback.isEmpty)
}

@Test func steppedSlideTicksPerStep() {
    let zoom = field("zoom")
    let rig = Rig(config(right: [zoom]))
    rig.handle(.armed, .began(zoom.id))
    rig.handle(.slide(zoom.id, delta: 0.05))
    #expect(rig.feel.ticks == 0)
    rig.handle(.slide(zoom.id, delta: 0.12))
    #expect(rig.feel.ticks == 2)
    rig.handle(.slide(zoom.id, delta: -0.09))
    #expect(rig.feel.ticks == 3)
    #expect(rig.fakes.log == ["press ⌘+", "press ⌘+", "press ⌘-"])
}

@Test func steppedSlideDoesNotTickWhenUnavailable() {
    let desktops = field("switchDesktops")
    let rig = Rig(config(right: [desktops]))
    rig.fakes.system.hotKeys[79]?.isEnabled = false
    rig.fakes.system.hotKeys[81]?.isEnabled = false
    rig.handle(.armed, .began(desktops.id), .slide(desktops.id, delta: 0.2))
    #expect(rig.feel.ticks == 0)
    #expect(rig.feedback.count == 1)
}

@Test func limitTicksOnce() {
    let volume = field("volume")
    let rig = Rig(config(right: [volume]))
    rig.fakes.audio.volume = 0.9
    rig.handle(.armed, .began(volume.id))
    rig.handle(.slide(volume.id, delta: 0.2))
    #expect(rig.feel.ticks == 1)
    rig.handle(.slide(volume.id, delta: 0.2))
    #expect(rig.feel.ticks == 1)
    rig.handle(.slide(volume.id, delta: -0.2))
    #expect(rig.feel.ticks == 1)
    rig.handle(.slide(volume.id, delta: 0.5))
    #expect(rig.feel.ticks == 2)
    rig.handle(.ended(volume.id))
    // A new gesture that is already at the end reaches it for the first time.
    rig.handle(.armed, .began(volume.id), .slide(volume.id, delta: 0.1))
    #expect(rig.feel.ticks == 3)
}

@Test(arguments: [true, false])
func hapticsOffMeansNoTicks(hasHaptics: Bool) {
    let zoom = field("zoom"), volume = field("volume"), play = field("playPause")
    var config = config(top: [play], right: [zoom, volume])
    config.hapticsEnabled = !hasHaptics
    let rig = Rig(config, haptics: hasHaptics)
    rig.fakes.audio.volume = 0.9
    rig.handle(.armed, .began(zoom.id), .slide(zoom.id, delta: 0.2), .ended(zoom.id))
    rig.handle(.armed, .began(volume.id), .slide(volume.id, delta: 0.2), .ended(volume.id))
    rig.handle(.armed, .began(play.id), .fire(play.id), .ended(play.id))
    #expect(rig.feel.ticks == 0)
    #expect(rig.fakes.log == ["press ⌘+", "press ⌘+", "volume 1.00", "media playPause"])
}

@Test func hudOffMeansNoFeedback() {
    let volume = field("volume"), play = field("playPause")
    var config = config(top: [play], right: [volume])
    config.showsHUD = false
    let rig = Rig(config)
    rig.handle(.armed, .began(volume.id), .slide(volume.id, delta: 0.1), .ended(volume.id))
    rig.handle(.armed, .began(play.id), .fire(play.id), .ended(play.id))
    #expect(rig.feedback.isEmpty)
    #expect(rig.fakes.log == ["volume 0.60", "media playPause"])
}

@Test func disarmedReleasesNothingButDisarms() {
    let rig = Rig(config(right: [field("volume")]))
    rig.handle(.armed, frameArrived: true)
    rig.handle(.disarmed, frameArrived: true)
    #expect(rig.feel.log == ["arm", "disarm"])
    #expect(rig.fakes.log.isEmpty)
}

@Test func unknownFieldIDIsIgnored() {
    let rig = Rig(config(right: [field("volume")]))
    let unknown = UUID()
    rig.handle(.armed)
    rig.handle(.began(unknown), frameArrived: true)
    rig.handle(.slide(unknown, delta: 0.1), .fire(unknown), frameArrived: true)
    rig.handle(.ended(unknown))
    #expect(rig.feel.log == ["arm", "release"])
    #expect(rig.fakes.log.isEmpty)
    #expect(rig.feedback.isEmpty)
}

/// The runner lets go of ⌘ only for the action the slide began with.
@Test func gestureKeepsItsActionWhenTheConfigChanges() {
    var switcher = field("switchApps")
    let rig = Rig(config(right: [switcher]))
    rig.handle(.armed, .began(switcher.id))
    rig.handle(.slide(switcher.id, delta: 0.1))
    switcher.action.id = ActionID(rawValue: "volume")
    rig.coordinator.config = config(right: [switcher])
    rig.handle(.slide(switcher.id, delta: 0.1))
    rig.coordinator.config = config()
    rig.handle(.ended(switcher.id))
    #expect(rig.fakes.log == ["hold ⌘", "press ⌘⇥", "press ⌘⇥", "release ⌘"])
}

@Test func cancelEndsTheOpenSlideAndForgetsTheGesture() {
    let switcher = field("switchApps")
    let rig = Rig(config(right: [switcher]))
    rig.handle(.armed, .began(switcher.id), .slide(switcher.id, delta: 0.1))
    rig.coordinator.cancel()
    rig.handle(.slide(switcher.id, delta: 0.1), frameArrived: true)
    #expect(rig.fakes.log == ["hold ⌘", "press ⌘⇥", "release ⌘"])
    #expect(rig.feel.log == ["arm", "engage", "tick", "release", "disarm"])
}

@Test func cancelWithoutGestureOnlyReleasesAndDisarms() {
    let rig = Rig(config())
    rig.coordinator.cancel()
    #expect(rig.feel.log == ["release", "disarm"])
    #expect(rig.fakes.log.isEmpty)
}
