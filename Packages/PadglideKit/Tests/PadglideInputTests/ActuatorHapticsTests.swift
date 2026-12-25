import Foundation
import PadglideCore
import Testing
@testable import PadglideInput

private final class FakeActuator: Actuator {
    var works = true
    private(set) var ticks = 0

    func actuate() -> Bool {
        if works { ticks += 1 }
        return works
    }
}

private final class Bench {
    /// The connected trackpads, by identifier.
    var trackpads: [UInt64: FakeActuator] = [:]
    /// Connected as well, but without an actuator.
    var silentTrackpads: [UInt64] = []
    var now: TimeInterval = 100
    private(set) var openings = 0

    func makeHaptics() -> ActuatorHaptics? {
        ActuatorHaptics(
            listTrackpads: { [unowned self] in trackpads.keys + silentTrackpads },
            openActuator: { [unowned self] id in
                openings += 1
                return trackpads[id]
            },
            clock: { [unowned self] in now }
        )
    }
}

struct ActuatorHapticsTests {
    private let bench = Bench()

    @Test func needsAnActuator() {
        #expect(bench.makeHaptics() == nil)
        bench.silentTrackpads = [1]
        #expect(bench.makeHaptics() == nil)
    }

    @Test func ticksOnEveryTrackpad() throws {
        let (one, two) = (FakeActuator(), FakeActuator())
        bench.trackpads = [1: one, 2: two]
        bench.silentTrackpads = [3]
        let haptics = try #require(bench.makeHaptics())
        haptics.tick()
        haptics.tick()
        #expect(one.ticks == 2)
        #expect(two.ticks == 2)
    }

    @Test func opensAgainAfterAFailure() throws {
        let (old, new) = (FakeActuator(), FakeActuator())
        bench.trackpads = [1: old]
        let haptics = try #require(bench.makeHaptics())
        old.works = false
        bench.trackpads = [1: new]
        bench.now += 10
        haptics.tick()
        #expect(new.ticks == 1)
        haptics.tick()
        #expect(new.ticks == 2)
        #expect(bench.openings == 2)
    }

    /// Opening takes milliseconds, so a dead actuator must not be opened with every tick.
    @Test func deadActuatorIsNotOpenedWithEveryTick() throws {
        let actuator = FakeActuator()
        bench.trackpads = [1: actuator]
        let haptics = try #require(bench.makeHaptics())
        actuator.works = false
        for _ in 0..<100 { haptics.tick() }
        #expect(bench.openings == 1)
        bench.now += 1
        for _ in 0..<100 { haptics.tick() }
        #expect(bench.openings == 2)
    }

    @Test func followsTrackpadsThatComeAndGo() throws {
        let (builtIn, external) = (FakeActuator(), FakeActuator())
        bench.trackpads = [1: builtIn]
        let haptics = try #require(bench.makeHaptics())
        bench.trackpads[2] = external
        bench.now += 1
        haptics.tick()
        #expect(builtIn.ticks == 1)
        #expect(external.ticks == 1)
        bench.trackpads[2] = nil
        bench.now += 1
        haptics.tick()
        haptics.tick()
        #expect(builtIn.ticks == 3)
        #expect(external.ticks == 2)
    }

    /// Without a trackpad at the start, the haptics come with the first one, but are not looked for with every tick.
    @Test func persistentHapticsWaitForATrackpad() {
        let actuator = FakeActuator()
        var attempts = 0
        let haptics = PersistentHaptics(
            make: { [bench] in
                attempts += 1
                return bench.makeHaptics()
            },
            clock: { [bench] in bench.now }
        )
        #expect(attempts == 1)

        bench.trackpads = [1: actuator]
        haptics.tick()
        #expect(attempts == 1)
        #expect(actuator.ticks == 0)

        bench.now += 5
        haptics.tick()
        haptics.tick()
        #expect(attempts == 2)
        #expect(actuator.ticks == 2)
    }
}
