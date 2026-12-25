import CoreGraphics
import PadglideCore
import Testing
@testable import PadglideInput

struct EventFilterTests {
    /// Every event type there is, and a few numbers beyond.
    private let allTypes: ClosedRange<UInt32> = 0...40
    private let pointerScrollAndGestures: Set<UInt32> = [5, 6, 18, 22, 29, 30, 31, 32]
    private let clicks: Set<UInt32> = [1, 2, 3, 4]

    private func droppedTypes(isOwn: Bool = false, engaged: Bool, swallowingClicks: Bool) -> Set<UInt32> {
        Set(allTypes.filter {
            EventFilter.shouldDrop(type: $0, isOwn: isOwn, engaged: engaged, swallowingClicks: swallowingClicks)
        })
    }

    @Test func modifierSetIgnoresFnAndCapsLock() {
        let ignored: CGEventFlags = [.maskSecondaryFn, .maskAlphaShift, .maskNumericPad, .maskHelp, .maskNonCoalesced]
        #expect(EventFilter.modifierSet(from: ignored) == [])
        #expect(EventFilter.modifierSet(from: ignored.union(.maskCommand)) == .command)
        #expect(EventFilter.modifierSet(from: .maskAlternate) == .option)
        #expect(EventFilter.modifierSet(from: .maskControl) == .control)
        #expect(EventFilter.modifierSet(from: .maskShift) == .shift)
        #expect(
            EventFilter.modifierSet(from: [.maskCommand, .maskAlternate, .maskControl, .maskShift])
                == [.command, .option, .control, .shift]
        )
    }

    @Test func ownEventsAreRecognised() {
        #expect(SyntheticMarker.value == 0x5041_4447)
        #expect(EventFilter.isOwn(SyntheticMarker.value))
        #expect(!EventFilter.isOwn(0))
        #expect(!EventFilter.isOwn(SyntheticMarker.value + 1))
    }

    @Test(arguments: [false, true], [false, true])
    func ownEventsAreNeverDropped(engaged: Bool, swallowingClicks: Bool) {
        #expect(droppedTypes(isOwn: true, engaged: engaged, swallowingClicks: swallowingClicks).isEmpty)
    }

    @Test func scrollDroppedOnlyWhileEngaged() {
        #expect(droppedTypes(engaged: true, swallowingClicks: false) == pointerScrollAndGestures)
        #expect(droppedTypes(engaged: false, swallowingClicks: false).isEmpty)
    }

    @Test func clicksDroppedOnlyInSwallowWindow() {
        #expect(droppedTypes(engaged: false, swallowingClicks: true) == clicks)
        #expect(droppedTypes(engaged: true, swallowingClicks: true) == clicks.union(pointerScrollAndGestures))
    }

    @Test(arguments: [10, 11, 12] as [UInt32])
    func keyEventsNeverDropped(type: UInt32) {
        for engaged in [false, true] {
            for swallowingClicks in [false, true] {
                #expect(!EventFilter.shouldDrop(
                    type: type, isOwn: false, engaged: engaged, swallowingClicks: swallowingClicks
                ))
            }
        }
    }
}
