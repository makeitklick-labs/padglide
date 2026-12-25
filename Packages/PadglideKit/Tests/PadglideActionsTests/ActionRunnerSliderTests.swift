import Foundation
import PadglideCore
import Testing
@testable import PadglideActions

private func ref(_ id: String, _ parameter: ActionParameter = .none) -> ActionRef {
    ActionRef(id: ActionID(rawValue: id), parameter: parameter)
}

private func pair(_ forward: ActionRef, _ backward: ActionRef) -> ActionRef {
    ref("customPair", .pair(forward: forward, backward: backward))
}

private func symbol(_ id: String) -> String {
    ActionCatalog.descriptor(ActionID(rawValue: id))!.symbol
}

private func unavailable(_ id: String, _ reason: UnavailableReason) -> ActionFeedback {
    .unavailable(symbol: symbol(id), reasonKey: reason.key)
}

private func level(_ id: String, _ value: Double) -> ActionFeedback {
    .level(symbol: symbol(id), value: value)
}

private func label(_ id: String) -> ActionFeedback {
    .label(symbol: symbol(id), titleKey: "action.\(id)")
}

/// Begins a slide and puts one output into it.
private func slide(
    _ action: ActionRef,
    _ output: SliderOutput,
    horizontal: Bool = false,
    on runner: ActionRunner
) -> ActionFeedback {
    runner.beginSlide(action)
    return runner.slide(action, output, horizontal: horizontal)
}

private final class FakeClock {
    var now: TimeInterval = 1000
}

private func runner(_ fakes: FakePorts, _ clock: FakeClock) -> ActionRunner {
    ActionRunner(ports: fakes.ports, clock: { clock.now })
}

/// A runner for which a second passes between any two readings of the time, so that nothing is held back.
private func unhurriedRunner(_ fakes: FakePorts) -> ActionRunner {
    var seconds: TimeInterval = 1000
    return ActionRunner(ports: fakes.ports, clock: {
        seconds += 1
        return seconds
    })
}

// MARK: Volume and brightness

@Test func volumeAddsAndClamps() {
    let fakes = FakePorts()
    fakes.audio.volume = 0.9
    let runner = ActionRunner(ports: fakes.ports)
    #expect(slide(ref("volume"), .value(0.3), on: runner) == level("volume", 1))
    #expect(runner.didHitLimit)
    #expect(fakes.log == ["volume 1.00"])
    #expect(fakes.audio.volume == 1)
}

@Test(arguments: ["volume", "brightness", "keyboardBrightness"])
func levelMovesFromWhereItIsAndStopsAtBothEnds(id: String) {
    let fakes = FakePorts()
    let runner = unhurriedRunner(fakes)
    let action = ref(id)
    #expect(slide(action, .value(0.25), on: runner) == level(id, 0.75))
    #expect(!runner.didHitLimit)
    #expect(runner.slide(action, .value(-1), horizontal: false) == level(id, 0))
    #expect(runner.didHitLimit)
    #expect(runner.slide(action, .value(0.5), horizontal: false) == level(id, 0.5))
    #expect(!runner.didHitLimit)
    let name = ["volume": "volume", "brightness": "display", "keyboardBrightness": "keyboard"][id]!
    #expect(fakes.log == ["\(name) 0.75", "\(name) 0.00", "\(name) 0.50"])
}

// MARK: Pace of the volume

/// Heard on the speakers of a MacBook: written with every frame of the trackpad, the sound jumps;
/// written 30 times a second, it glides.
@Test func volumeIsWrittenWithEveryFourthFrame() {
    let fakes = FakePorts()
    let clock = FakeClock()
    let runner = runner(fakes, clock)
    let action = ref("volume")
    runner.beginSlide(action)
    // Twelve frames, 8 ms apart: 0 to 88 ms.
    for _ in 0..<12 {
        _ = runner.slide(action, .value(0.01), horizontal: false)
        clock.now += 0.008
    }
    // Written at 0 ms, 32 ms and 64 ms, each time with everything that has added up.
    #expect(fakes.log == ["volume 0.51", "volume 0.55", "volume 0.59"])
}

/// What is shown follows the finger, also where the system is not told yet.
@Test func feedbackFollowsEveryMovementOfTheVolume() {
    let fakes = FakePorts()
    let clock = FakeClock()
    let runner = runner(fakes, clock)
    let action = ref("volume")
    runner.beginSlide(action)
    #expect(runner.slide(action, .value(0.01), horizontal: false) == level("volume", 0.51))
    #expect(runner.slide(action, .value(0.01), horizontal: false) == level("volume", 0.52))
    #expect(runner.slide(action, .value(0.5), horizontal: false) == level("volume", 1))
    #expect(runner.didHitLimit)
    #expect(fakes.log == ["volume 0.51"])
}

@Test func heldBackVolumeIsWrittenWhenTheSlideEnds() {
    let fakes = FakePorts()
    let clock = FakeClock()
    let runner = runner(fakes, clock)
    let action = ref("volume")
    runner.beginSlide(action)
    _ = runner.slide(action, .value(0.01), horizontal: false)
    _ = runner.slide(action, .value(0.01), horizontal: false)
    runner.endSlide(action)
    #expect(fakes.log == ["volume 0.51", "volume 0.52"])
    // Nothing is left over for the next slide.
    runner.catchUp()
    runner.beginSlide(action)
    runner.endSlide(action)
    #expect(fakes.log == ["volume 0.51", "volume 0.52"])
}

/// A finger that stops must not leave the volume one step behind until it lifts.
@Test func heldBackVolumeIsWrittenAsSoonAsThereIsTime() {
    let fakes = FakePorts()
    let clock = FakeClock()
    let runner = runner(fakes, clock)
    let action = ref("volume")
    runner.beginSlide(action)
    _ = runner.slide(action, .value(0.01), horizontal: false)
    clock.now += 0.008
    _ = runner.slide(action, .value(0.01), horizontal: false)
    runner.catchUp()
    #expect(fakes.log == ["volume 0.51"])
    clock.now += 0.03
    runner.catchUp()
    #expect(fakes.log == ["volume 0.51", "volume 0.52"])
    // Once only.
    clock.now += 1
    runner.catchUp()
    runner.endSlide(action)
    #expect(fakes.log == ["volume 0.51", "volume 0.52"])
}

@Test func catchUpWithoutSlideDoesNothing() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    runner.catchUp()
    #expect(fakes.log.isEmpty)
}

/// The display follows smoothly when it is set with every frame.
@Test(arguments: ["brightness", "keyboardBrightness"])
func brightnessIsWrittenWithEveryMovement(id: String) {
    let fakes = FakePorts()
    let clock = FakeClock()
    let runner = runner(fakes, clock)
    let action = ref(id)
    runner.beginSlide(action)
    for _ in 0..<3 {
        _ = runner.slide(action, .value(0.01), horizontal: false)
    }
    let name = id == "brightness" ? "display" : "keyboard"
    #expect(fakes.log == ["\(name) 0.51", "\(name) 0.52", "\(name) 0.53"])
}

/// A device that only takes certain values must not swallow small movements.
@Test func smallMovementsAddUpOnADeviceWithCoarseSteps() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    let action = ref("keyboardBrightness")
    runner.beginSlide(action)
    for _ in 0..<3 {
        _ = runner.slide(action, .value(0.01), horizontal: false)
        fakes.brightness.keyboard = 0.5
    }
    #expect(fakes.log == ["keyboard 0.51", "keyboard 0.52", "keyboard 0.53"])
}

@Test func newSlideReadsTheLevelAgain() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    _ = slide(ref("volume"), .value(0.1), on: runner)
    runner.endSlide(ref("volume"))
    fakes.audio.volume = 0.2
    #expect(slide(ref("volume"), .value(0.1), on: runner) == level("volume", 0.2 + 0.1))
}

@Test func volumeWithoutControlIsUnavailable() {
    let fakes = FakePorts()
    fakes.audio.volume = nil
    let runner = ActionRunner(ports: fakes.ports)
    #expect(slide(ref("volume"), .value(0.1), on: runner) == unavailable("volume", .noVolumeControl))
    #expect(!runner.didHitLimit)
    #expect(fakes.log.isEmpty)
}

/// As the volume keys of the keyboard do.
@Test func raisingTheVolumeUnmutes() {
    let fakes = FakePorts()
    fakes.audio.isMuted = true
    let runner = unhurriedRunner(fakes)
    let action = ref("volume")
    #expect(slide(action, .value(0.1), on: runner) == level("volume", 0.6))
    _ = runner.slide(action, .value(0.1), horizontal: false)
    #expect(fakes.log == ["volume 0.60", "mute false", "volume 0.70"])
    #expect(fakes.audio.isMuted == false)
}

@Test func loweringTheVolumeDoesNotUnmute() {
    let fakes = FakePorts()
    fakes.audio.isMuted = true
    let runner = unhurriedRunner(fakes)
    let action = ref("volume")
    _ = slide(action, .value(-0.1), on: runner)
    #expect(fakes.log == ["volume 0.40"])
    #expect(fakes.audio.isMuted == true)
    // Turning back upwards within the same slide does.
    _ = runner.slide(action, .value(0.1), horizontal: false)
    #expect(fakes.log == ["volume 0.40", "volume 0.50", "mute false"])
}

/// Some devices mute themselves at the lower end.
@Test func deviceThatMutesItselfMeanwhileIsUnmutedAgain() {
    let fakes = FakePorts()
    let runner = unhurriedRunner(fakes)
    let action = ref("volume")
    _ = slide(action, .value(0.1), on: runner)
    _ = runner.slide(action, .value(-1), horizontal: false)
    fakes.audio.isMuted = true
    _ = runner.slide(action, .value(0.1), horizontal: false)
    #expect(fakes.log.suffix(2) == ["volume 0.10", "mute false"])
}

@Test func otherLevelsLeaveTheSoundMuted() {
    let fakes = FakePorts()
    fakes.audio.isMuted = true
    let runner = ActionRunner(ports: fakes.ports)
    _ = slide(ref("brightness"), .value(0.1), on: runner)
    #expect(fakes.log == ["display 0.60"])
}

@Test func refusedVolumeDoesNotUnmute() {
    let fakes = FakePorts()
    fakes.audio.isMuted = true
    fakes.audio.setVolumeWorks = false
    let runner = ActionRunner(ports: fakes.ports)
    _ = slide(ref("volume"), .value(0.1), on: runner)
    #expect(fakes.log == ["volume 0.60"])
}

@Test func brightnessWithoutBuiltInDisplayIsUnavailable() {
    let fakes = FakePorts()
    fakes.brightness.display = nil
    let runner = ActionRunner(ports: fakes.ports)
    #expect(slide(ref("brightness"), .value(0.1), on: runner) == unavailable("brightness", .noBuiltInDisplay))
    #expect(fakes.log.isEmpty)
}

@Test func keyboardBrightnessWithoutBacklightIsUnavailable() {
    let fakes = FakePorts()
    fakes.brightness.keyboard = nil
    let feedback = slide(ref("keyboardBrightness"), .value(0.1), on: ActionRunner(ports: fakes.ports))
    #expect(feedback == unavailable("keyboardBrightness", .keyboardBacklight))
    #expect(fakes.log.isEmpty)
}

@Test func refusedLevelIsUnavailable() {
    let fakes = FakePorts()
    fakes.audio.setVolumeWorks = false
    fakes.brightness.setDisplayWorks = false
    fakes.brightness.setKeyboardWorks = false
    let runner = ActionRunner(ports: fakes.ports)
    // The movement would lead to the top, but a refused command does not count as hitting the end.
    for (id, reason) in [
        ("volume", UnavailableReason.noVolumeControl),
        ("brightness", .noBuiltInDisplay),
        ("keyboardBrightness", .keyboardBacklight),
    ] {
        #expect(slide(ref(id), .value(1), on: runner) == unavailable(id, reason), "\(id)")
        #expect(!runner.didHitLimit, "\(id)")
    }
}

// MARK: Scrolling

@Test func scrollVerticalUsesDy() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    #expect(slide(ref("scroll"), .value(0.1), on: runner) == ActionFeedback.none)
    #expect(fakes.log == ["scroll 0 200"])
}

/// The port scrolls to the left for a positive `dx`, and moving the finger to the right means right.
@Test func scrollHorizontalUsesDx() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    _ = slide(ref("scroll"), .value(0.1), horizontal: true, on: runner)
    _ = runner.slide(ref("scroll"), .value(-0.05), horizontal: true)
    #expect(fakes.log == ["scroll -200 0", "scroll 100 0"])
}

@Test func scrollCarriesFractionsOfAPixelOver() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    let action = ref("scroll")
    runner.beginSlide(action)
    // 0.4 pixels each.
    for _ in 0..<5 {
        _ = runner.slide(action, .value(0.0002), horizontal: false)
    }
    #expect(fakes.log == ["scroll 0 1", "scroll 0 1"])
}

// MARK: Track position

@Test func trackPositionScalesByDuration() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    #expect(slide(ref("trackPosition"), .value(0.1), on: runner) == level("trackPosition", 0.35))
    #expect(!runner.didHitLimit)
    #expect(fakes.log == ["position 70"])
}

@Test func trackPositionStopsAtBothEnds() {
    let fakes = FakePorts()
    let clock = FakeClock()
    let runner = runner(fakes, clock)
    #expect(slide(ref("trackPosition"), .value(1), on: runner) == level("trackPosition", 1))
    #expect(runner.didHitLimit)
    clock.now += 1
    #expect(runner.slide(ref("trackPosition"), .value(-2), horizontal: false) == level("trackPosition", 0))
    #expect(runner.didHitLimit)
    #expect(fakes.log == ["position 200", "position 0"])
}

@Test func trackPositionIsSetAtMostTenTimesASecond() {
    let fakes = FakePorts()
    let clock = FakeClock()
    let runner = runner(fakes, clock)
    let action = ref("trackPosition")
    runner.beginSlide(action)
    // 100 movements of 0.5 s each, 100 per second.
    for _ in 0..<100 {
        _ = runner.slide(action, .value(0.0025), horizontal: false)
        clock.now += 0.01
    }
    #expect(fakes.log.count == 10)
    runner.endSlide(action)
    #expect(fakes.log.count == 11)
    #expect(fakes.log.last == "position 100")
}

@Test func heldBackPositionIsSetAtTheEnd() {
    let fakes = FakePorts()
    let clock = FakeClock()
    let runner = runner(fakes, clock)
    let action = ref("trackPosition")
    _ = slide(action, .value(0.1), on: runner)
    #expect(runner.slide(action, .value(0.1), horizontal: false) == level("trackPosition", 0.45))
    #expect(fakes.log == ["position 70"])
    runner.endSlide(action)
    runner.endSlide(action)
    #expect(fakes.log == ["position 70", "position 90"])
}

@Test func setPositionIsNotRepeatedAtTheEnd() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    _ = slide(ref("trackPosition"), .value(0.1), on: runner)
    runner.endSlide(ref("trackPosition"))
    #expect(fakes.log == ["position 70"])
}

/// The position of the player lags behind what is wanted while calls are held back.
@Test func trackPositionIsReadOnceAtTheBeginning() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    runner.beginSlide(ref("trackPosition"))
    fakes.media.current = (position: 10, duration: 200)
    #expect(runner.slide(ref("trackPosition"), .value(0.1), horizontal: false) == level("trackPosition", 0.35))
}

@Test func trackPositionWithoutPlayerIsUnavailable() {
    let fakes = FakePorts()
    fakes.media.current = nil
    let runner = ActionRunner(ports: fakes.ports)
    #expect(slide(ref("trackPosition"), .value(0.1), on: runner) == unavailable("trackPosition", .noPlayer))
    runner.endSlide(ref("trackPosition"))
    #expect(!runner.didHitLimit)
    #expect(fakes.log.isEmpty)
}

@Test func playerThatRefusesIsLeftAlone() {
    let fakes = FakePorts()
    fakes.media.setPositionWorks = false
    let clock = FakeClock()
    let runner = runner(fakes, clock)
    let action = ref("trackPosition")
    #expect(slide(action, .value(0.1), on: runner) == unavailable("trackPosition", .noPlayer))
    clock.now += 1
    #expect(runner.slide(action, .value(0.1), horizontal: false) == unavailable("trackPosition", .noPlayer))
    runner.endSlide(action)
    #expect(fakes.log == ["position 70"])
}

// MARK: Stepped sliders

@Test(arguments: [
    ("zoom", "press ⌘+", "press ⌘-"),
    ("switchTabs", "press ⌃⇥", "press ⌃⇧⇥"),
    ("switchDesktops", "press ⌃#124", "press ⌃#123"),
    ("undoRedo", "press ⇧⌘z", "press ⌘z"),
])
func steppedSliderPressesOncePerStep(id: String, forward: String, backward: String) {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    #expect(slide(ref(id), .steps(2), on: runner) == label(id))
    #expect(runner.slide(ref(id), .steps(-1), horizontal: false) == label(id))
    #expect(!runner.didHitLimit)
    #expect(fakes.log == [forward, forward, backward])
}

@Test func zoomStepsPressPlusOrMinus() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    _ = slide(ref("zoom"), .steps(2), on: runner)
    #expect(fakes.log == ["press ⌘+", "press ⌘+"])
    fakes.log = []
    _ = runner.slide(ref("zoom"), .steps(-1), horizontal: false)
    #expect(fakes.log == ["press ⌘-"])
}

@Test func switchAppsHoldsCommandUntilEnd() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    let action = ref("switchApps")
    #expect(slide(action, .steps(1), on: runner) == ActionFeedback.none)
    _ = runner.slide(action, .steps(1), horizontal: false)
    #expect(fakes.log == ["hold ⌘", "press ⌘⇥", "press ⌘⇥"])
    runner.endSlide(action)
    runner.endSlide(action)
    #expect(fakes.log == ["hold ⌘", "press ⌘⇥", "press ⌘⇥", "release ⌘"])
}

@Test func switchAppsBackwardAddsShift() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    _ = slide(ref("switchApps"), .steps(-2), on: runner)
    #expect(fakes.log == ["hold ⌘", "press ⇧⌘⇥", "press ⇧⌘⇥"])
}

@Test func switchAppsWithoutStepsNeverHoldsCommand() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    _ = slide(ref("switchApps"), .steps(0), on: runner)
    runner.endSlide(ref("switchApps"))
    runner.beginSlide(ref("switchApps"))
    runner.endSlide(ref("switchApps"))
    #expect(fakes.log.isEmpty)
}

@Test func beginningAnotherSlideEndsTheOpenOne() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    _ = slide(ref("switchApps"), .steps(1), on: runner)
    runner.beginSlide(ref("volume"))
    #expect(fakes.log == ["hold ⌘", "press ⌘⇥", "release ⌘"])
}

@Test func switchDesktopsDisabledIsUnavailable() {
    let fakes = FakePorts()
    fakes.system.hotKeys[79]?.isEnabled = false
    fakes.system.hotKeys[81]?.isEnabled = false
    let runner = ActionRunner(ports: fakes.ports)
    let expected = unavailable("switchDesktops", .shortcutDisabled)
    #expect(slide(ref("switchDesktops"), .steps(2), on: runner) == expected)
    #expect(runner.slide(ref("switchDesktops"), .steps(-1), horizontal: false) == expected)
    #expect(fakes.log.isEmpty)
}

// MARK: Own pair

@Test func customPairRunsForwardAndBackward() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    let action = pair(ref("copy"), ref("paste"))
    #expect(slide(action, .steps(2), on: runner) == label("copy"))
    #expect(runner.slide(action, .steps(-1), horizontal: false) == label("paste"))
    #expect(fakes.log == ["press ⌘c", "press ⌘c", "press ⌘v"])
}

@Test func customPairStopsAtAHalfThatCannotWork() {
    let fakes = FakePorts()
    fakes.system.openPathWorks = false
    let action = pair(ref("openApp", .path("/Applications/Gone.app")), ref("paste"))
    let runner = ActionRunner(ports: fakes.ports)
    #expect(slide(action, .steps(3), on: runner) == unavailable("openApp", .targetMissing))
    #expect(fakes.log == ["open path /Applications/Gone.app"])
}

@Test func sliderWithWrongParameterIsUnavailable() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    #expect(slide(ref("customPair"), .steps(1), on: runner) == unavailable("customPair", .invalidSetting))
    let sliderAsHalf = pair(ref("volume"), ref("paste"))
    #expect(slide(sliderAsHalf, .steps(1), on: runner) == unavailable("customPair", .invalidSetting))
    #expect(slide(ref("volume", .text("x")), .value(0.1), on: runner) == unavailable("volume", .invalidSetting))
    #expect(fakes.log.isEmpty)
}

// MARK: All sliders

@Test func endSlideIsSafeWithoutBegin() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    for descriptor in ActionCatalog.all where descriptor.kind != .key {
        runner.endSlide(ActionRef(id: descriptor.id, parameter: .none))
    }
    #expect(fakes.log.isEmpty)
}

@Test func everySliderHasAnExecutor() {
    let sliders = ActionCatalog.all.filter { $0.kind != .key }
    #expect(sliders.count == 11)
    for descriptor in sliders {
        let fakes = FakePorts()
        let runner = ActionRunner(ports: fakes.ports)
        let parameter: ActionParameter = descriptor.parameter == .pair
            ? .pair(forward: ref("copy"), backward: ref("paste"))
            : .none
        let action = ActionRef(id: descriptor.id, parameter: parameter)
        let output: SliderOutput = descriptor.kind == .slider(.continuous) ? .value(0.1) : .steps(1)
        _ = slide(action, output, on: runner)
        #expect(!fakes.log.isEmpty, "\(descriptor.id.rawValue)")
    }
}

@Test func outputOfTheWrongStyleDoesNothing() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    for descriptor in ActionCatalog.all where descriptor.kind != .key {
        let action = ActionRef(id: descriptor.id, parameter: .none)
        let output: SliderOutput = descriptor.kind == .slider(.continuous) ? .steps(1) : .value(0.1)
        #expect(slide(action, output, on: runner) == ActionFeedback.none, "\(descriptor.id.rawValue)")
        #expect(!runner.didHitLimit)
    }
    #expect(fakes.log.isEmpty)
}
