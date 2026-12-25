import CoreGraphics
import Foundation
import PadglideCore

/// Holds the pointer during a gesture and keeps movement, scrolling and the click after a tap from the other apps.
///
/// An active event tap delays all input if the app hangs. Therefore it is switched on only while it has work.
public final class EventSuppressor: PointerSuppressing {
    /// Behind the `ModifierMonitor`, which has to see what is dropped here. Its tap being at the head is not
    /// enough: this one is created later and would land in front of it.
    static let placement = CGEventTapPlacement.tailAppendEventTap

    /// Without a frame for this long, the gesture is considered lost and the pointer is let go.
    private static let patience: TimeInterval = 1

    private let pointer: any PointerControlling
    private let makeTap: (@escaping EventTap.Handler) -> (any SwitchableTap)?
    private let clock: () -> TimeInterval
    private let schedule: (TimeInterval, @escaping () -> Void) -> Void

    private var tap: (any SwitchableTap)?
    private var armedPosition: CGPoint?
    /// Where the pointer is held, `nil` unless engaged.
    private var heldPosition: CGPoint?
    private var lastSign: TimeInterval = 0
    /// Counts engagements, so that a check left over from an earlier one does nothing.
    private var generation = 0
    private var swallowEnd = -TimeInterval.infinity
    /// Types of the button-up events whose button-down was dropped.
    private var pendingUps: Set<UInt32> = []

    private var isEngaged: Bool { heldPosition != nil }
    private var isSwallowingClicks: Bool { clock() < swallowEnd }

    public convenience init() {
        self.init(
            pointer: SystemPointer(),
            makeTap: { handler in
                EventTap(
                    types: EventFilter.movementTypes.union(EventFilter.clickTypes),
                    placement: Self.placement, isListenOnly: false, handler: handler
                )
            },
            clock: { ProcessInfo.processInfo.systemUptime },
            schedule: { delay, work in DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work) }
        )
    }

    init(
        pointer: any PointerControlling,
        makeTap: @escaping (@escaping EventTap.Handler) -> (any SwitchableTap)?,
        clock: @escaping () -> TimeInterval,
        schedule: @escaping (TimeInterval, @escaping () -> Void) -> Void
    ) {
        self.pointer = pointer
        self.makeTap = makeTap
        self.clock = clock
        self.schedule = schedule
    }

    // MARK: Pointer

    public func arm() {
        armedPosition = pointer.position
    }

    public func disarm() {
        armedPosition = nil
    }

    public func engage() {
        guard let position = armedPosition ?? heldPosition ?? pointer.position else { return }
        armedPosition = nil
        heldPosition = position
        generation += 1
        updateTap()
        pin()
        scheduleCheck(after: Self.patience)
    }

    public func pin() {
        guard let heldPosition else { return }
        lastSign = clock()
        // Dropping the movement events is not enough: the visible pointer moves on without them.
        pointer.move(to: heldPosition)
    }

    public func release() {
        guard isEngaged else { return }
        heldPosition = nil
        pointer.followMouse()
        updateTap()
    }

    private func scheduleCheck(after delay: TimeInterval) {
        schedule(delay) { [weak self, generation] in
            guard let self, isEngaged, generation == self.generation else { return }
            let remaining = lastSign + Self.patience - clock()
            if remaining > 0 {
                scheduleCheck(after: remaining)
            } else {
                release()
            }
        }
    }

    // MARK: Clicks

    public func swallowClicks(for seconds: TimeInterval) {
        swallowEnd = max(swallowEnd, clock() + seconds)
        updateTap()
        scheduleWindowEnd()
    }

    private func scheduleWindowEnd() {
        schedule(swallowEnd - clock()) { [weak self] in
            guard let self else { return }
            if isSwallowingClicks {
                scheduleWindowEnd()
            } else {
                updateTap()
            }
        }
    }

    // MARK: Events

    private func updateTap() {
        let hasWork = isEngaged || isSwallowingClicks || !pendingUps.isEmpty
        if hasWork, tap == nil {
            tap = makeTap { [weak self] type, event in
                self?.lets(type.rawValue, isOwn: event.isOwn) ?? true
            }
        }
        guard let tap, tap.isEnabled != hasWork else { return }
        tap.isEnabled = hasWork
    }

    /// Whether the other apps get the event.
    private func lets(_ type: UInt32, isOwn: Bool) -> Bool {
        guard !isOwn else { return true }
        let isDropped = EventFilter.shouldDrop(
            type: type, isOwn: false, engaged: isEngaged, swallowingClicks: isSwallowingClicks
        )
        guard EventFilter.clickTypes.contains(type) else { return !isDropped }

        // A button-up shares the fate of its button-down, whenever it comes. Otherwise an app would get
        // half a click, or go on dragging.
        defer { updateTap() }
        let isDown = type == CGEventType.leftMouseDown.rawValue || type == CGEventType.rightMouseDown.rawValue
        guard isDown else { return pendingUps.remove(type) == nil }
        let up = type + 1
        if isDropped {
            pendingUps.insert(up)
        } else {
            pendingUps.remove(up)
        }
        return !isDropped
    }
}

/// Reads and sets the position of the mouse pointer.
protocol PointerControlling {
    var position: CGPoint? { get }
    func move(to position: CGPoint)
    /// Ends the pause of about a quarter of a second in which macOS ignores the mouse after `move(to:)`.
    func followMouse()
}

private struct SystemPointer: PointerControlling {
    var position: CGPoint? { CGEvent(source: nil)?.location }

    func move(to position: CGPoint) {
        CGWarpMouseCursorPosition(position)
    }

    func followMouse() {
        CGAssociateMouseAndMouseCursorPosition(1)
    }
}
