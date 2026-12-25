import Foundation
import Testing
@testable import PadglideCore

struct GestureEngineTests {
    /// Music keys on top, brightness left, volume right, all with ⌘.
    private let standard = Config.standard

    private func field(_ id: String) -> Field {
        Field(action: ActionRef(id: ActionID(rawValue: id), parameter: .none))
    }

    private func config(_ layers: Layer...) -> Config {
        var config = Config.standard
        config.layers = layers
        return config
    }

    private func check(
        _ config: Config, _ steps: [Step], _ expected: [String],
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        #expect(outline(run(config, steps), config) == expected, sourceLocation: sourceLocation)
    }

    private let volumeSlide = ["armed", "began volume", "slide volume", "ended volume"]
    private let playPauseTap = ["armed", "began playPause", "fire playPause", "ended playPause"]

    // MARK: Sliding and tapping

    @Test func slideOnRightEdge() {
        let events = run(standard, [.mods(.command), .down(0.95, 0.3), .move(to: 0.95, 0.6), .up])
        #expect(outline(events, standard) == volumeSlide)
        #expect(slideDeltas(events).count > 10)
        #expect(abs(slideDeltas(events).reduce(0, +) - 0.27) <= 0.02)
    }

    @Test func slidingDownIsNegative() {
        let events = run(standard, [.mods(.command), .down(0.95, 0.6), .move(to: 0.95, 0.3), .up])
        #expect(abs(slideDeltas(events).reduce(0, +) + 0.27) <= 0.02)
    }

    @Test func tapOnTopFieldFiresThatField() {
        check(standard, [.mods(.command), .down(0.5, 0.95), .wait(0.1), .up], playPauseTap)
    }

    @Test func secondLayerUsesItsOwnFields() {
        let config = config(standard.layers[0], Layer(modifiers: [.option], top: [field("mute")]))
        check(config, [.mods(.option), .down(0.5, 0.95), .wait(0.1), .up],
              ["armed", "began mute", "fire mute", "ended mute"])
    }

    @Test func longPressIsNotATap() {
        check(standard, [.mods(.command), .down(0.5, 0.95), .wait(0.5), .up], ["armed", "disarmed"])
    }

    @Test func slidingOnAKeyFieldDoesNothing() {
        check(standard, [.mods(.command), .down(0.4, 0.95), .move(to: 0.7, 0.95), .up], ["armed", "disarmed"])
    }

    @Test func tappingASliderFieldDoesNothing() {
        check(standard, [.mods(.command), .down(0.95, 0.5), .wait(0.1), .up], ["armed", "disarmed"])
    }

    /// Out and back within the time of a tap.
    @Test func wanderingFingerIsNotATapEvenIfItReturns() {
        check(standard,
              [.mods(.command), .down(0.5, 0.95), .move(to: 0.55, 0.95), .move(to: 0.5, 0.95), .up],
              ["armed", "disarmed"])
    }

    @Test func movingAcrossTheEdgeIsIgnored() {
        check(standard, [.mods(.command), .down(0.95, 0.5), .move(to: 0.6, 0.5), .up], ["armed", "disarmed"])
    }

    /// Moving the pointer from the edge into the middle and then up or down is no slide.
    @Test func movementAcrossTheEdgeRulesOutALaterSlide() {
        check(standard, [
            .mods(.command), .down(0.95, 0.3), .move(to: 0.85, 0.3), .move(to: 0.85, 0.7), .up,
        ], ["armed", "disarmed"])
        check(standard, [
            .mods(.command), .down(0.95, 0.1), .move(to: 0.70, 0.1), .move(to: 0.70, 0.9), .up,
        ], ["armed", "disarmed"])
        let config = config(Layer(modifiers: [.command], top: [field("trackPosition")]))
        check(config, [
            .mods(.command), .down(0.2, 0.95), .move(to: 0.2, 0.85), .move(to: 0.8, 0.85), .up,
        ], ["armed", "disarmed"])
    }

    @Test func movementAcrossTheEdgeDisarmsAtOnceAndSpendsTheFinger() {
        let steps: [Step] = [.mods(.command), .down(0.95, 0.3), .move(to: 0.90, 0.3)]
        check(standard, steps, ["armed", "disarmed"])
        check(standard, steps + [.mods([]), .mods(.command), .move(to: 0.90, 0.7), .up], ["armed", "disarmed"])
    }

    /// Too little movement for a direction, but the finger is no longer at the edge.
    @Test func leavingTheEdgeStripRulesOutALaterSlide() {
        let steps: [Step] = [.mods(.command), .down(0.825, 0.3), .move(to: 0.81, 0.31)]
        check(standard, steps, ["armed", "disarmed"])
        check(standard, steps + [.move(to: 0.83, 0.32), .move(to: 0.83, 0.7), .up], ["armed", "disarmed"])
    }

    /// One coarse frame that would be long and straight enough for a slide.
    @Test func leavingTheEdgeStripWinsOverRecognition() {
        let engine = GestureEngine(config: standard)
        var events = engine.handle(.modifiers(.command))
        events += engine.handle(.frame(TouchFrame(time: 1, touches: [Touch(id: 1, x: 0.825, y: 0.3)])))
        events += engine.handle(.frame(TouchFrame(time: 1.01, touches: [Touch(id: 1, x: 0.81, y: 0.4)])))
        #expect(events == [.armed, .disarmed])
    }

    @Test func slightlySlantedSlideBegins() {
        check(standard, [.mods(.command), .down(0.95, 0.3), .move(to: 0.93, 0.6), .up], volumeSlide)
    }

    @Test func undecidedDiagonalWaitsForTheDirection() {
        let diagonal: [Step] = [.mods(.command), .down(0.95, 0.3), .move(to: 0.91, 0.38)]
        check(standard, diagonal, ["armed"])
        check(standard, diagonal + [.move(to: 0.91, 0.6), .up], volumeSlide)
        // 0.04 across is a longer way on the trackpad than 0.05 along.
        check(standard, [.mods(.command), .down(0.95, 0.3), .move(to: 0.91, 0.35)], ["armed", "disarmed"])
    }

    /// 0.10 up and 0.05 across is 2:1 in trackpad units, but the trackpad is wider than it is high.
    @Test func dominanceIsMeasuredInMillimetres() {
        let steps: [Step] = [.mods(.command), .down(0.95, 0.5), .move(to: 0.90, 0.6), .up]
        check(standard, steps, ["armed", "disarmed"])
        let square = GestureEngine(config: standard, aspectRatio: 1)
        #expect(outline(inputs(steps).flatMap(square.handle), standard) == volumeSlide)
    }

    @Test func horizontalSliderOnTopEdge() {
        let config = config(Layer(modifiers: [.command], top: [field("trackPosition")]))
        let events = run(config, [.mods(.command), .down(0.3, 0.95), .move(to: 0.6, 0.95), .up])
        #expect(outline(events, config)
            == ["armed", "began trackPosition", "slide trackPosition", "ended trackPosition"])
        #expect(abs(slideDeltas(events).reduce(0, +) - 0.27) <= 0.02)
    }

    @Test func sliderKeepsRunningOutsideItsField() {
        let names = ["mute", "volume", "playPause", "nextTrack", "previousTrack", "copy"]
        let config = config(Layer(modifiers: [.command], top: names.map(field)))
        let events = run(config, [.mods(.command), .down(0.25, 0.95), .move(to: 0.75, 0.95), .up])
        #expect(outline(events, config) == volumeSlide)
        #expect(abs(slideDeltas(events).reduce(0, +) - 0.47) <= 0.02)
    }

    @Test func sliderKeepsRunningAwayFromTheEdge() {
        let events = run(standard, [
            .mods(.command), .down(0.95, 0.3), .move(to: 0.95, 0.4), .move(to: 0.5, 0.4), .move(to: 0.5, 0.6), .up,
        ])
        #expect(outline(events, standard) == volumeSlide)
        #expect(abs(slideDeltas(events).reduce(0, +) - 0.27) <= 0.02)
        #expect(!slideDeltas(events).contains(0), "movement across the edge is no slide")
    }

    @Test func sensitivityAndInversionAreNotAppliedByEngine() {
        var config = standard
        config.layers[0].right[0].sensitivity = 4
        config.layers[0].right[0].isInverted = true
        let events = run(config, [.mods(.command), .down(0.95, 0.3), .move(to: 0.95, 0.6), .up])
        #expect(abs(slideDeltas(events).reduce(0, +) - 0.27) <= 0.02)
    }

    // MARK: Corners

    /// The corner belongs to the top edge, but nobody slides down a row of keys.
    @Test func slideDownFromATopCornerMovesTheSliderBesideIt() {
        let events = run(standard, [.mods(.command), .down(0.05, 0.9), .move(to: 0.05, 0.5), .up])
        #expect(outline(events, standard) == ["armed", "began brightness", "slide brightness", "ended brightness"])
        #expect(abs(slideDeltas(events).reduce(0, +) + 0.37) <= 0.02)
    }

    @Test func slideDownFromTheOtherTopCornerMovesTheSliderThere() {
        check(standard, [.mods(.command), .down(0.95, 0.95), .move(to: 0.95, 0.6), .up], volumeSlide)
    }

    @Test func tapInACornerStillFiresTheFieldOnTop() {
        check(standard, [.mods(.command), .down(0.05, 0.95), .wait(0.1), .up],
              ["armed", "began previousTrack", "fire previousTrack", "ended previousTrack"])
    }

    @Test func slidingAlongTheKeysFromACornerDoesNothing() {
        check(standard, [.mods(.command), .down(0.05, 0.95), .move(to: 0.4, 0.95), .up], ["armed", "disarmed"])
    }

    @Test func diagonalOutOfACornerDoesNothing() {
        check(standard, [.mods(.command), .down(0.05, 0.95), .move(to: 0.4, 0.5), .up], ["armed", "disarmed"])
    }

    @Test func slideUpFromABottomCornerMovesTheLastSliderOfTheSide() {
        let config = config(Layer(
            modifiers: [.command], bottom: [field("playPause")], right: [field("brightness"), field("volume")]
        ))
        check(config, [.mods(.command), .down(0.95, 0.05), .move(to: 0.95, 0.5), .up], volumeSlide)
    }

    /// With a slider on both edges, the direction decides.
    @Test func cornerBetweenTwoSlidersGoesByDirection() {
        let config = config(Layer(modifiers: [.command], top: [field("trackPosition")], left: [field("volume")]))
        check(config, [.mods(.command), .down(0.05, 0.95), .move(to: 0.05, 0.5), .up], volumeSlide)
        check(config, [.mods(.command), .down(0.05, 0.95), .move(to: 0.5, 0.95), .up],
              ["armed", "began trackPosition", "slide trackPosition", "ended trackPosition"])
    }

    /// Starting just inside the upper strip, the finger is out of it before it has travelled far enough to count.
    @Test func slideOutOfACornerOfTwoSlidersBeginsEvenWhenItLeavesTheUpperStripEarly() {
        let config = config(Layer(modifiers: [.command], top: [field("trackPosition")], left: [field("volume")]))
        check(config, [.mods(.command), .down(0.05, 0.83), .move(to: 0.05, 0.5), .up], volumeSlide)
    }

    @Test func keyBesideACornerIsNotReachedBySliding() {
        let config = config(Layer(modifiers: [.command], top: [field("playPause")], left: [field("mute")]))
        check(config, [.mods(.command), .down(0.05, 0.95), .move(to: 0.05, 0.5), .up], ["armed", "disarmed"])
    }

    @Test func restingFingerInACornerSlidesTheSliderBesideIt() {
        check(standard, [.down(0.95, 0.95), .wait(0.5), .mods(.command), .move(to: 0.95, 0.6), .up], volumeSlide)
    }

    // MARK: Normal use of the trackpad

    @Test func noModifierNoEvents() {
        check(standard, [.down(0.95, 0.3), .move(to: 0.95, 0.6), .up, .down(0.5, 0.95), .wait(0.1), .up], [])
    }

    /// Such a layer cannot be created in the app, but a file could contain it.
    @Test func layerWithoutModifiersNeverApplies() {
        let config = config(Layer(modifiers: [], top: [field("mute")]))
        check(config, [.mods([]), .down(0.5, 0.95), .wait(0.1), .up], [])
    }

    @Test func disabledConfigNoEvents() {
        var config = standard
        config.isEnabled = false
        check(config, [
            .mods(.command), .down(0.95, 0.3), .move(to: 0.95, 0.6), .up, .down(0.5, 0.95), .wait(0.1), .up,
        ], [])
    }

    @Test func wrongModifierNoEvents() {
        check(standard, [.mods([.command, .shift]), .down(0.95, 0.3), .move(to: 0.95, 0.6), .up], [])
    }

    @Test func touchInCenterNoEvents() {
        check(standard, [.mods(.command), .down(0.5, 0.5), .move(to: 0.5, 0.7), .up], [])
    }

    @Test func touchOnEmptyEdgeNoEvents() {
        check(standard, [.mods(.command), .down(0.5, 0.05), .wait(0.1), .up], [])
    }

    @Test func touchFromCenterStaysIgnoredInsideAField() {
        check(standard, [
            .mods(.command), .down(0.5, 0.5), .move(to: 0.95, 0.5), .move(to: 0.95, 0.8),
            .mods([]), .mods(.command), .move(to: 0.95, 0.4), .up,
        ], [])
    }

    @Test func unknownActionNoEvents() {
        let config = config(Layer(modifiers: [.command], top: [field("fromTheFuture")]))
        check(config, [.mods(.command), .down(0.5, 0.95), .wait(0.1), .up], [])
    }

    // MARK: More than one finger

    @Test func secondFingerBeforeRecognitionDisarms() {
        check(standard, [
            .mods(.command), .down(0.95, 0.3), .secondFinger(0.7, 0.3), .move(to: 0.95, 0.6),
            .move(to: 0.95, 0.2), .up,
        ], ["armed", "disarmed"])
    }

    @Test func secondFingerOnAKeyFieldPreventsTheTap() {
        check(standard, [.mods(.command), .down(0.5, 0.95), .secondFinger(0.6, 0.95), .wait(0.05), .up],
              ["armed", "disarmed"])
    }

    @Test func secondFingerDuringSlideEndsIt() {
        check(standard, [
            .mods(.command), .down(0.95, 0.3), .move(to: 0.95, 0.5), .secondFinger(0.7, 0.3),
            .move(to: 0.95, 0.8), .up,
        ], volumeSlide)
    }

    @Test func twoFingersInTheFirstFrameNeverArm() {
        check(standard, [.mods(.command), .twoDown(0.95, 0.3, 0.8, 0.3), .move(to: 0.95, 0.6), .up], [])
    }

    @Test func fingerLeftOverFromTwoStaysIgnored() {
        check(standard, [
            .mods(.command), .twoDown(0.6, 0.3, 0.95, 0.3), .firstFingerUp, .move(to: 0.95, 0.6),
            .mods([]), .mods(.command), .move(to: 0.95, 0.3), .up,
        ], [])
    }

    /// Scrolling without a modifier, one finger lifts, then ⌘ is pressed.
    @Test func fingerLeftOverFromScrollingDoesNotArmWithLaterModifier() {
        check(standard, [
            .twoDown(0.6, 0.3, 0.95, 0.3), .move(to: 0.6, 0.5), .firstFingerUp,
            .mods(.command), .move(to: 0.95, 0.6), .up,
        ], [])
    }

    @Test func recognisesAgainAfterAllFingersLifted() {
        check(standard, [
            .mods(.command), .twoDown(0.95, 0.3, 0.8, 0.3), .up, .down(0.95, 0.3), .move(to: 0.95, 0.6), .up,
        ], volumeSlide)
    }

    /// One finger replaced by another between two frames is no clean lift.
    @Test func changedTouchIDIsNeitherATapNorANewTouch() {
        let engine = GestureEngine(config: standard)
        var events = engine.handle(.modifiers(.command))
        events += engine.handle(.frame(TouchFrame(time: 0.9, touches: [])))
        events += engine.handle(.frame(TouchFrame(time: 1, touches: [Touch(id: 1, x: 0.5, y: 0.95)])))
        events += engine.handle(.frame(TouchFrame(time: 1.1, touches: [Touch(id: 2, x: 0.5, y: 0.95)])))
        events += engine.handle(.frame(TouchFrame(time: 1.2, touches: [])))
        #expect(events == [.armed, .disarmed])
    }

    // MARK: Keys

    @Test func keyPressBlocksUntilModifiersReleased() {
        check(standard, [.mods(.command), .key, .down(0.95, 0.3), .move(to: 0.95, 0.6), .up], [])
        check(standard, [
            .mods(.command), .key, .down(0.95, 0.3), .move(to: 0.95, 0.6), .up,
            .mods([]), .mods(.command), .down(0.95, 0.3), .move(to: 0.95, 0.6), .up,
        ], volumeSlide)
    }

    @Test func keyPressBlocksAcrossAChangeOfModifiers() {
        check(standard, [
            .mods(.command), .key, .mods([.command, .shift]), .mods(.shift), .mods(.command),
            .down(0.95, 0.3), .move(to: 0.95, 0.6), .up,
        ], [])
    }

    @Test func keyPressEndsWhatIsRunning() {
        check(standard, [.mods(.command), .down(0.5, 0.95), .key, .up], ["armed", "disarmed"])
        check(standard, [.mods(.command), .down(0.95, 0.3), .move(to: 0.95, 0.5), .key, .move(to: 0.95, 0.8), .up],
              volumeSlide)
    }

    @Test func keyPressWithoutModifiersDoesNothing() {
        check(standard, [.key, .mods(.command), .down(0.5, 0.95), .wait(0.1), .up], playPauseTap)
    }

    // MARK: Mouse button

    @Test func mouseButtonCancelsRunningGesture() {
        check(standard, [
            .mods(.command), .down(0.95, 0.3), .move(to: 0.95, 0.5), .mouse(true), .move(to: 0.95, 0.8), .up,
        ], volumeSlide)
        check(standard, [.mods(.command), .down(0.5, 0.95), .mouse(true), .up, .mouse(false)], ["armed", "disarmed"])
    }

    @Test func nothingRecognisedWhileButtonDown() {
        check(standard, [
            .mods(.command), .mouse(true), .down(0.95, 0.3), .move(to: 0.95, 0.6), .up,
            .down(0.5, 0.95), .wait(0.1), .up,
        ], [])
        check(standard, [.mouse(true), .down(0.95, 0.3), .mods(.command), .move(to: 0.95, 0.6), .up], [])
    }

    @Test func recognisesAgainAfterButtonRelease() {
        check(standard, [.mods(.command), .mouse(true), .mouse(false), .down(0.5, 0.95), .wait(0.1), .up], playPauseTap)
    }

    /// The finger that clicked is still down when the button comes up again.
    @Test func fingerThatClickedNeverTriggers() {
        check(standard, [.mods(.command), .down(0.5, 0.95), .mouse(true), .mouse(false), .wait(0.05), .up],
              ["armed", "disarmed"])
        check(standard, [
            .mods(.command), .down(0.5, 0.95), .mouse(true), .mouse(false), .mods([]), .mods(.command), .up,
        ], ["armed", "disarmed"])
        check(standard, [
            .mods(.command), .mouse(true), .down(0.95, 0.3), .mouse(false), .move(to: 0.95, 0.6),
            .mods([]), .mods(.command), .move(to: 0.95, 0.3), .up,
        ], [])
    }

    // MARK: Modifiers during a touch

    @Test func releasingModifierEndsGesture() {
        check(standard, [
            .mods(.command), .down(0.95, 0.3), .move(to: 0.95, 0.5), .mods([]), .move(to: 0.95, 0.8), .up,
        ], volumeSlide)
        check(standard, [.mods(.command), .down(0.5, 0.95), .mods([]), .up], ["armed", "disarmed"])
    }

    @Test func addingAModifierEndsGesture() {
        check(standard, [
            .mods(.command), .down(0.95, 0.3), .move(to: 0.95, 0.5), .mods([.command, .shift]),
            .move(to: 0.95, 0.8), .up,
        ], volumeSlide)
    }

    @Test func repeatedModifiersChangeNothing() {
        check(standard, [
            .mods(.command), .down(0.95, 0.3), .mods(.command), .move(to: 0.95, 0.5), .mods(.command),
            .move(to: 0.95, 0.6), .up,
        ], volumeSlide)
    }

    @Test func restingFingerThenModifierArms() {
        check(standard, [.down(0.95, 0.3), .wait(1), .mods(.command), .move(to: 0.95, 0.6), .up], volumeSlide)
    }

    @Test func restingFingerSlidesFromWhereTheModifierFindsIt() {
        check(standard, [.down(0.5, 0.5), .move(to: 0.95, 0.5), .mods(.command), .move(to: 0.95, 0.8), .up], volumeSlide)
        // The way to the edge took 0.45, only what comes after the key press counts.
        let events = run(standard, [
            .down(0.95, 0.75), .move(to: 0.95, 0.3), .mods(.command), .move(to: 0.95, 0.6), .up,
        ])
        #expect(outline(events, standard) == volumeSlide)
        #expect(abs(slideDeltas(events).reduce(0, +) - 0.27) <= 0.02)
    }

    /// For example ⌘C with a finger resting at the top: it lifts before the C is pressed.
    @Test func restingFingerNeverTaps() {
        check(standard, [.down(0.5, 0.95), .wait(1), .mods(.command), .wait(0.05), .up], ["armed", "disarmed"])
        // 0.35 s since touchdown, 0.15 s since the key press.
        check(standard, [.down(0.5, 0.95), .wait(0.2), .mods(.command), .wait(0.15), .up], ["armed", "disarmed"])
    }

    @Test func quickTouchdownThenModifierTaps() {
        check(standard, [.down(0.5, 0.95), .wait(0.1), .mods(.command), .wait(0.1), .up], playPauseTap)
    }

    /// Without an empty frame before it, nobody knows how long the finger has been there.
    @Test func fingerAlreadyDownInTheFirstFrameSlidesButNeverTaps() {
        let tap: [Step] = [.mods(.command), .down(0.5, 0.95), .wait(0.1), .up]
        let slide: [Step] = [.mods(.command), .down(0.95, 0.3), .move(to: 0.95, 0.6), .up]

        let fresh = GestureEngine(config: standard)
        #expect(inputs(tap).flatMap(fresh.handle) == [.armed, .disarmed])
        #expect(outline(inputs(tap).flatMap(fresh.handle), standard) == playPauseTap, "its lift was seen")
        _ = fresh.reset()
        #expect(inputs(tap).flatMap(fresh.handle) == [.armed, .disarmed])
        _ = fresh.reset()
        #expect(outline(inputs(slide).flatMap(fresh.handle), standard) == volumeSlide)
    }

    /// ⌘ and ⇧ never go down at the same instant.
    @Test func restingFingerArmsTheLayerOfAChord() {
        let config = config(
            standard.layers[0], Layer(modifiers: [.command, .shift], right: [field("brightness")])
        )
        check(config, [
            .down(0.95, 0.3), .mods(.command), .mods([.command, .shift]), .move(to: 0.95, 0.6), .up,
        ], ["armed", "disarmed", "armed", "began brightness", "slide brightness", "ended brightness"])
    }

    /// The layer of the first key has nothing where the finger rests.
    @Test func chordWithRestingFingerWorksInAnyKeyOrder() {
        let config = config(
            standard.layers[0], Layer(modifiers: [.command, .shift], bottom: [field("volume")])
        )
        let orders: [[Step]] = [
            [.mods(.command), .mods([.command, .shift])],
            [.mods(.shift), .mods([.command, .shift])],
            [.mods([.command, .shift])],
        ]
        for order in orders {
            check(config, [.down(0.4, 0.05), .wait(0.1)] + order + [.move(to: 0.7, 0.05), .up], volumeSlide)
        }
    }

    @Test func restingFingerOutsideStartsOnlyWithAnotherModifierPress() {
        let intoTheField: [Step] = [.down(0.5, 0.5), .mods(.command), .move(to: 0.95, 0.5)]
        check(standard, intoTheField + [.move(to: 0.95, 0.8), .up], [])
        check(standard, intoTheField + [.mods([]), .mods(.command), .move(to: 0.95, 0.8), .up], volumeSlide)
    }

    /// ⌘ and ⇧ never come up at the same instant either.
    @Test func releasingPartOfAChordDoesNotArmTheRest() {
        let config = config(
            standard.layers[0], Layer(modifiers: [.command, .shift], top: [field("mute")])
        )
        check(config, [
            .mods([.command, .shift]), .down(0.5, 0.95), .wait(0.4), .mods(.command), .up, .mods([]),
        ], ["armed", "disarmed"])
    }

    @Test func modifierThatEndsASlideDoesNotStartAnother() {
        let config = config(
            standard.layers[0], Layer(modifiers: [.command, .shift], right: [field("mute")])
        )
        check(config, [
            .mods(.command), .down(0.95, 0.3), .move(to: 0.95, 0.5), .mods([.command, .shift]), .wait(0.05), .up,
        ], volumeSlide)
    }

    // MARK: Changes from outside

    @Test func resetEndsWhatIsRunning() {
        let engine = GestureEngine(config: standard)
        #expect(engine.reset() == [])

        _ = inputs([.mods(.command), .down(0.5, 0.95)]).flatMap(engine.handle)
        #expect(engine.reset() == [.disarmed])

        _ = inputs([.down(0.95, 0.3), .move(to: 0.95, 0.5)]).flatMap(engine.handle)
        #expect(engine.reset() == [.ended(standard.layers[0].right[0].id)])
        #expect(engine.reset() == [])
    }

    @Test func resetForgetsTouchesAndLocksButNotTheHeldModifiers() {
        let engine = GestureEngine(config: standard)
        _ = inputs([.mods(.command), .key, .twoDown(0.95, 0.3, 0.8, 0.3)]).flatMap(engine.handle)
        _ = engine.reset()
        let events = inputs([.up, .down(0.5, 0.95), .wait(0.1), .up]).flatMap(engine.handle)
        #expect(outline(events, standard) == playPauseTap)
    }

    @Test func resetDoesNotForgetAPressedButton() {
        let engine = GestureEngine(config: standard)
        _ = inputs([.mods(.command), .mouse(true)]).flatMap(engine.handle)
        _ = engine.reset()
        #expect(inputs([.up, .down(0.5, 0.95), .wait(0.1), .up]).flatMap(engine.handle) == [])
    }

    /// Otherwise the pointer would stay pinned after switching the app off.
    @Test func disablingClosesTheRunningGestureOnTheNextInput() {
        let engine = GestureEngine(config: standard)
        _ = inputs([.mods(.command), .down(0.95, 0.3), .move(to: 0.95, 0.5)]).flatMap(engine.handle)
        engine.config.isEnabled = false
        let rest = inputs([.down(0.95, 0.6), .up, .down(0.5, 0.95), .up]).flatMap(engine.handle)
        #expect(rest == [.ended(standard.layers[0].right[0].id)])
    }

    @Test func removingTheFieldUnderTheFingerDisarms() {
        let engine = GestureEngine(config: standard)
        _ = inputs([.up, .mods(.command), .down(0.5, 0.95)]).flatMap(engine.handle)
        engine.config.layers[0].top.remove(at: 1)
        #expect(engine.handle(.frame(TouchFrame(time: 100.05, touches: []))) == [.disarmed])
    }

    // MARK: Recordings

    @Test func recordingReplayMatchesLiveRun() throws {
        let steps: [Step] = [
            .up, .mods(.command), .down(0.95, 0.3), .move(to: 0.95, 0.6), .up, .mouse(true), .mouse(false),
            .down(0.5, 0.95), .wait(0.1), .up, .key, .mods([]),
        ]
        let recording = Recording(aspectRatio: 1.625, inputs: inputs(steps))
        let restored = try JSONDecoder().decode(Recording.self, from: JSONEncoder().encode(recording))
        #expect(restored.inputs == recording.inputs)
        #expect(restored.replay(config: standard) == run(standard, steps))
        #expect(outline(restored.replay(config: standard), standard) == volumeSlide + playPauseTap)
    }

    @Test func recordingReplayUsesItsAspectRatio() {
        let steps: [Step] = [.mods(.command), .down(0.95, 0.5), .move(to: 0.90, 0.6), .up]
        let square = Recording(aspectRatio: 1, inputs: inputs(steps))
        #expect(outline(square.replay(config: standard), standard) == volumeSlide)
    }
}
