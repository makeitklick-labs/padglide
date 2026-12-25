import CoreGraphics
import Foundation
import PadglideCore
import Testing
@testable import PadglideInput

/// The suppressor with a pointer, an event tap and a clock that exist only here.
@MainActor
private final class Bench {
    final class FakeTap: SwitchableTap {
        var isEnabled = false
    }

    final class FakePointer: PointerControlling {
        var position: CGPoint? = CGPoint(x: 10, y: 10)
        private(set) var moves = 0
        /// Whether the mouse moves the pointer. Moving it by program stops that for a moment.
        private(set) var followsMouse = true

        func move(to position: CGPoint) {
            self.position = position
            moves += 1
            followsMouse = false
        }

        func followMouse() {
            followsMouse = true
        }
    }

    let pointer = FakePointer()
    let tap = FakeTap()
    var hasPermission = true
    /// How much too early the next timer fires.
    var timerError: TimeInterval = 0
    private var now: TimeInterval = 100
    private var scheduled: [(due: TimeInterval, work: () -> Void)] = []
    private var handler: EventTap.Handler?
    private(set) lazy var suppressor = EventSuppressor(
        pointer: pointer,
        makeTap: { [unowned self] handler in
            guard hasPermission else { return nil }
            self.handler = handler
            return tap
        },
        clock: { [unowned self] in now },
        schedule: { [unowned self] delay, work in
            scheduled.append((now + delay - timerError, work))
            timerError = 0
        }
    )

    func advance(by seconds: TimeInterval) {
        let end = now + seconds
        while let index = scheduled.indices.filter({ scheduled[$0].due <= end }).min(by: { scheduled[$0].due < scheduled[$1].due }) {
            let next = scheduled.remove(at: index)
            now = max(now, next.due)
            next.work()
        }
        now = end
    }

    /// Whether the other apps get the event. A switched-off tap lets everything through.
    func passes(_ type: UInt32, isOwn: Bool = false) throws -> Bool {
        guard tap.isEnabled, let handler else { return true }
        let event = try makeEvent(type, isOwn: isOwn)
        return handler(event.type, event)
    }
}

@MainActor
struct EventSuppressorTests {
    private let bench = Bench()
    private var suppressor: EventSuppressor { bench.suppressor }
    private var pointer: Bench.FakePointer { bench.pointer }
    private let armedAt = CGPoint(x: 10, y: 10)
    private let elsewhere = CGPoint(x: 50, y: 60)

    // MARK: Pointer

    @Test func engageReturnsToWhereItWasArmed() {
        suppressor.arm()
        pointer.position = elsewhere
        #expect(pointer.moves == 0)
        suppressor.engage()
        #expect(pointer.position == armedAt)
        pointer.position = elsewhere
        suppressor.pin()
        #expect(pointer.position == armedAt)
    }

    @Test func engageWithoutArmHoldsTheCurrentPosition() {
        suppressor.arm()
        suppressor.disarm()
        pointer.position = elsewhere
        suppressor.engage()
        #expect(pointer.position == elsewhere)
        suppressor.release()
        pointer.position = armedAt
        suppressor.engage()
        #expect(pointer.position == armedAt)
    }

    @Test func pointerIsFreeUnlessEngaged() {
        suppressor.release()
        suppressor.pin()
        suppressor.arm()
        suppressor.pin()
        suppressor.engage()
        suppressor.release()
        suppressor.release()
        pointer.position = elsewhere
        suppressor.pin()
        #expect(pointer.position == elsewhere)
    }

    @Test func releaseLetsThePointerFollowTheMouseAtOnce() {
        suppressor.engage()
        suppressor.pin()
        #expect(!pointer.followsMouse)
        suppressor.release()
        #expect(pointer.followsMouse)

        // The same when no frames come and it releases itself.
        suppressor.engage()
        #expect(!pointer.followsMouse)
        bench.advance(by: 1.1)
        #expect(pointer.followsMouse)
    }

    @Test func pointerIsHeldEvenWithoutATap() {
        bench.hasPermission = false
        suppressor.arm()
        pointer.position = elsewhere
        suppressor.engage()
        #expect(pointer.position == armedAt)
        // The permission came in the meantime.
        suppressor.release()
        bench.hasPermission = true
        suppressor.engage()
        #expect(bench.tap.isEnabled)
    }

    // MARK: Tap

    @Test func tapIsOnOnlyWhileThereIsWork() {
        #expect(!bench.tap.isEnabled)
        suppressor.arm()
        #expect(!bench.tap.isEnabled)
        suppressor.engage()
        #expect(bench.tap.isEnabled)
        suppressor.release()
        #expect(!bench.tap.isEnabled)
        suppressor.swallowClicks(for: 0.35)
        #expect(bench.tap.isEnabled)
        bench.advance(by: 0.34)
        #expect(bench.tap.isEnabled)
        bench.advance(by: 0.02)
        #expect(!bench.tap.isEnabled)
    }

    @Test func engagedDropsMovementButNotClicksKeysOrOwnEvents() throws {
        suppressor.engage()
        for type in [5, 6, 18, 22, 29, 30, 31, 32] as [UInt32] {
            #expect(try !bench.passes(type))
            #expect(try bench.passes(type, isOwn: true))
        }
        for type in [1, 2, 3, 4, 10, 11, 12] as [UInt32] {
            #expect(try bench.passes(type))
        }
    }

    /// The clock and the timers need not agree to the last digit. The tap must not stay on because of that.
    @Test func earlyTimersStillSwitchTheTapOff() {
        bench.timerError = 0.001
        suppressor.swallowClicks(for: 0.35)
        bench.advance(by: 0.36)
        #expect(!bench.tap.isEnabled)
        bench.timerError = 0.001
        suppressor.engage()
        bench.advance(by: 1.01)
        #expect(!bench.tap.isEnabled)
    }

    // MARK: Self-release

    @Test func releasesItselfWhenNoFramesCome() {
        suppressor.engage()
        bench.advance(by: 0.9)
        #expect(bench.tap.isEnabled)
        bench.advance(by: 0.2)
        #expect(!bench.tap.isEnabled)
        pointer.position = elsewhere
        suppressor.pin()
        #expect(pointer.position == elsewhere)
    }

    @Test func framesKeepItEngaged() {
        suppressor.engage()
        for _ in 0..<10 {
            bench.advance(by: 0.6)
            suppressor.pin()
            #expect(bench.tap.isEnabled)
        }
        bench.advance(by: 0.9)
        #expect(bench.tap.isEnabled)
        bench.advance(by: 0.2)
        #expect(!bench.tap.isEnabled)
    }

    @Test func leftoverCheckDoesNotEndTheNextGesture() {
        suppressor.engage()
        bench.advance(by: 0.8)
        suppressor.release()
        suppressor.engage()
        bench.advance(by: 0.9)
        #expect(bench.tap.isEnabled)
        bench.advance(by: 0.2)
        #expect(!bench.tap.isEnabled)
    }

    // MARK: Clicks

    /// The order in which a tap arrives: engage, swallow, release.
    @Test func releaseLeavesTheSwallowWindowOpen() throws {
        suppressor.engage()
        suppressor.swallowClicks(for: 0.35)
        suppressor.release()
        #expect(try bench.passes(5))
        #expect(try !bench.passes(1))
        #expect(try !bench.passes(2))
        bench.advance(by: 0.4)
        #expect(try bench.passes(1))
        #expect(try bench.passes(2))
    }

    @Test(arguments: [(1, 2), (3, 4)] as [(UInt32, UInt32)])
    func buttonUpFollowsItsDroppedDown(down: UInt32, up: UInt32) throws {
        suppressor.swallowClicks(for: 0.35)
        #expect(try !bench.passes(down))
        bench.advance(by: 2)
        #expect(bench.tap.isEnabled)
        #expect(try !bench.passes(up))
        #expect(!bench.tap.isEnabled)
    }

    /// Without its button-up, the app that got the button-down would go on dragging.
    @Test func buttonUpPassesIfItsDownDid() throws {
        #expect(try bench.passes(1))
        suppressor.swallowClicks(for: 0.35)
        #expect(try bench.passes(2))
        #expect(try !bench.passes(1))
        #expect(try bench.passes(4))
        #expect(try !bench.passes(2))
    }

    /// The button-up of a dropped click got lost: the next click is a normal one.
    @Test func lostButtonUpDoesNotCostTheNextClick() throws {
        suppressor.swallowClicks(for: 0.35)
        #expect(try !bench.passes(1))
        bench.advance(by: 1)
        #expect(try bench.passes(1))
        #expect(!bench.tap.isEnabled)
    }

    @Test func ownClicksPassAndLeaveThePairAlone() throws {
        suppressor.swallowClicks(for: 0.35)
        #expect(try !bench.passes(1))
        #expect(try bench.passes(2, isOwn: true))
        #expect(try bench.passes(1, isOwn: true))
        #expect(try !bench.passes(2))
    }

    @Test func secondTapExtendsTheWindow() throws {
        suppressor.swallowClicks(for: 0.35)
        bench.advance(by: 0.3)
        suppressor.swallowClicks(for: 0.35)
        bench.advance(by: 0.3)
        #expect(try !bench.passes(1))
        #expect(try !bench.passes(2))
        bench.advance(by: 0.1)
        #expect(!bench.tap.isEnabled)
    }
}
