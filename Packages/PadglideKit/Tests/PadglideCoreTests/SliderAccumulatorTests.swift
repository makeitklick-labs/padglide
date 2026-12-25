import Testing
@testable import PadglideCore

/// The single value of a continuous output; fails the test for anything else.
private func value(_ output: SliderOutput?) -> Double {
    guard case .value(let value) = output else {
        Issue.record("expected .value, got \(String(describing: output))")
        return .nan
    }
    return value
}

@Test func continuousPassesDeltaTimesSensitivity() {
    var slider = SliderAccumulator(style: .continuous, sensitivity: 2.0, isInverted: false)
    #expect(abs(value(slider.add(0.1)) - 0.2) < 1e-9)
    #expect(abs(value(slider.add(-0.1)) + 0.2) < 1e-9)
}

@Test func invertedFlipsSign() {
    var continuous = SliderAccumulator(style: .continuous, sensitivity: 1, isInverted: true)
    #expect(abs(value(continuous.add(0.1)) + 0.1) < 1e-9)
    #expect(abs(value(continuous.add(-0.1)) - 0.1) < 1e-9)

    var stepped = SliderAccumulator(style: .stepped, sensitivity: 1, isInverted: true)
    #expect(stepped.add(0.1) == .steps(-1))
}

@Test func steppedEmitsOnePerEightPercent() {
    var slider = SliderAccumulator(style: .stepped, sensitivity: 1, isInverted: false)
    #expect(slider.add(0.05) == nil)
    #expect(slider.add(0.05) == .steps(1))
    // 0.02 is left over: 0.059 more stays short of a step, another 0.002 completes it.
    #expect(slider.add(0.059) == nil)
    #expect(slider.add(0.002) == .steps(1))
}

@Test func steppedBackwardsEmitsNegative() {
    var slider = SliderAccumulator(style: .stepped, sensitivity: 1, isInverted: false)
    #expect(slider.add(-0.05) == nil)
    #expect(slider.add(-0.05) == .steps(-1))
    // The remainder is -0.02 and keeps counting backwards.
    #expect(slider.add(-0.061) == .steps(-1))
}

@Test func steppedCapsAtFivePerCall() {
    var slider = SliderAccumulator(style: .stepped, sensitivity: 1, isInverted: false)
    #expect(slider.add(1.0) == .steps(5))
    // The excess is gone: a fresh step needs the full distance again.
    #expect(slider.add(0.079) == nil)
    #expect(slider.add(0.002) == .steps(1))
    #expect(slider.add(-1.0) == .steps(-5))
    #expect(slider.add(-0.079) == nil)
}

@Test func steppedMultipliesTravelBySensitivity() {
    var slider = SliderAccumulator(style: .stepped, sensitivity: 2, isInverted: false)
    #expect(slider.add(0.09) == .steps(2))
}

@Test func zeroDeltaGivesNil() {
    var continuous = SliderAccumulator(style: .continuous, sensitivity: 1, isInverted: false)
    var stepped = SliderAccumulator(style: .stepped, sensitivity: 1, isInverted: false)
    #expect(continuous.add(0) == nil)
    #expect(stepped.add(0) == nil)
}
