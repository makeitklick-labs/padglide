import CMultitouch
import Foundation
import PadglideCore

/// Makes the trackpads tick through Apple's private MultitouchSupport framework.
///
/// All of them tick, because only the one with a finger on it is felt.
public final class ActuatorHaptics: HapticPerforming {
    private let listTrackpads: () -> [UInt64]
    private let openActuator: (UInt64) -> (any Actuator)?
    private let clock: () -> TimeInterval

    private var actuators: [UInt64: any Actuator] = [:]
    private var lastLook: TimeInterval = 0

    /// `nil` if no trackpad has an actuator.
    public convenience init?() {
        self.init(
            listTrackpads: { MultitouchDevice.all().map(\.id) },
            openActuator: TrackpadActuator.init,
            clock: { ProcessInfo.processInfo.systemUptime }
        )
    }

    init?(
        listTrackpads: @escaping () -> [UInt64],
        openActuator: @escaping (UInt64) -> (any Actuator)?,
        clock: @escaping () -> TimeInterval
    ) {
        self.listTrackpads = listTrackpads
        self.openActuator = openActuator
        self.clock = clock
        lookForTrackpads()
        guard !actuators.isEmpty else { return nil }
    }

    public func tick() {
        actuators = actuators.filter { $0.value.actuate() }
        // Trackpads come and go, and an actuator may be lost during sleep. Opening one takes milliseconds,
        // so this does not happen with every tick.
        guard clock() - lastLook >= 1 else { return }
        let ticked = Set(actuators.keys)
        lookForTrackpads()
        actuators = actuators.filter { ticked.contains($0.key) || $0.value.actuate() }
    }

    /// Opens what is new and forgets what is gone.
    private func lookForTrackpads() {
        lastLook = clock()
        var found: [UInt64: any Actuator] = [:]
        for id in listTrackpads() {
            found[id] = actuators[id] ?? openActuator(id)
        }
        actuators = found
    }
}

/// Haptics that do not give up when no trackpad with an actuator is connected yet.
public final class PersistentHaptics: HapticPerforming {
    /// Looking takes milliseconds, so it does not happen with every tick.
    private static let pause: TimeInterval = 5

    private let make: () -> ActuatorHaptics?
    private let clock: () -> TimeInterval
    private var haptics: ActuatorHaptics?
    private var lastAttempt: TimeInterval

    public convenience init() {
        self.init(make: { ActuatorHaptics() }, clock: { ProcessInfo.processInfo.systemUptime })
    }

    init(make: @escaping () -> ActuatorHaptics?, clock: @escaping () -> TimeInterval) {
        self.make = make
        self.clock = clock
        lastAttempt = clock()
        haptics = make()
    }

    public func tick() {
        if haptics == nil, clock() - lastAttempt >= Self.pause {
            lastAttempt = clock()
            haptics = make()
        }
        haptics?.tick()
    }
}

/// The part of a trackpad that can be felt.
protocol Actuator: AnyObject {
    /// Returns whether it worked.
    func actuate() -> Bool
}

private final class TrackpadActuator: Actuator {
    private let actuator: CFTypeRef

    init?(trackpad: UInt64) {
        guard let actuator = MTActuatorCreateFromDeviceID(trackpad)?.takeRetainedValue(),
              MTActuatorOpen(actuator) == 0 else { return nil }
        self.actuator = actuator
    }

    deinit { _ = MTActuatorClose(actuator) }

    func actuate() -> Bool {
        // 3 is the one of the predefined patterns that was felt in the preliminary test.
        MTActuatorActuate(actuator, 3, 0, 0, 0) == 0
    }
}
