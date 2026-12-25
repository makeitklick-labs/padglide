import CoreGraphics
import Foundation
import PadglideCore

/// An event tap that can be switched on and off.
protocol SwitchableTap: AnyObject {
    var isEnabled: Bool { get set }
}

/// A thin layer over `CGEventTap`. Used on the main thread, where the handler is called as well.
final class EventTap: SwitchableTap {
    /// Returns whether the event is let through. Without effect if the tap only listens.
    typealias Handler = (CGEventType, CGEvent) -> Bool

    /// Called after macOS had switched the tap off and it is on again. Events may have been missed.
    var onInterruption: (() -> Void)?

    var isEnabled = false {
        didSet {
            guard let port else { return }
            CGEvent.tapEnable(tap: port, enable: isEnabled)
        }
    }

    private let handler: Handler
    private var port: CFMachPort?
    private var source: CFRunLoopSource?

    /// Starts switched off. `nil` without the Accessibility permission.
    init?(types: Set<UInt32>, placement: CGEventTapPlacement, isListenOnly: Bool, handler: @escaping Handler) {
        self.handler = handler
        // Without this check, macOS would ask for Input Monitoring, which the app does not need.
        guard Permissions.isAccessibilityGranted else { return nil }

        let callback: CGEventTapCallBack = { _, type, event, context in
            guard let context else { return Unmanaged.passUnretained(event) }
            let tap = Unmanaged<EventTap>.fromOpaque(context).takeUnretainedValue()
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                tap.resume()
                return Unmanaged.passUnretained(event)
            }
            return tap.handler(type, event) ? Unmanaged.passUnretained(event) : nil
        }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: placement,
            options: isListenOnly ? .listenOnly : .defaultTap,
            eventsOfInterest: types.reduce(0) { $0 | (1 << CGEventMask($1)) },
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return nil }
        // macOS creates taps switched on.
        CGEvent.tapEnable(tap: port, enable: false)
        self.port = port
        source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }

    deinit {
        guard let port else { return }
        CGEvent.tapEnable(tap: port, enable: false)
        CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        CFMachPortInvalidate(port)
    }

    /// The notice also comes after switching the tap off on purpose; then it stays off. It comes late, so the tap
    /// may be on again already, as after every start. Then nothing was missed.
    private func resume() {
        guard isEnabled, let port else { return }
        let wasOff = !CGEvent.tapIsEnabled(tap: port)
        CGEvent.tapEnable(tap: port, enable: true)
        if wasOff { onInterruption?() }
    }
}

/// Decides about single events. The types are the numbers of `CGEventType`, which has no names for gestures.
enum EventFilter {
    static let clickTypes: Set<UInt32> = [1, 2, 3, 4]
    /// Moving and dragging (5, 6), scrolling (22) and the gestures: 18 rotate, 29 gesture, 30 magnify,
    /// 31 swipe, 32 smart magnify.
    static let movementTypes: Set<UInt32> = [5, 6, 18, 22, 29, 30, 31, 32]

    /// Ignores fn, caps lock and the numeric pad.
    static func modifierSet(from flags: CGEventFlags) -> ModifierSet {
        var modifiers: ModifierSet = []
        if flags.contains(.maskCommand) { modifiers.insert(.command) }
        if flags.contains(.maskAlternate) { modifiers.insert(.option) }
        if flags.contains(.maskControl) { modifiers.insert(.control) }
        if flags.contains(.maskShift) { modifiers.insert(.shift) }
        return modifiers
    }

    static func isOwn(_ userData: Int64) -> Bool {
        userData == SyntheticMarker.value
    }

    static func shouldDrop(type: UInt32, isOwn: Bool, engaged: Bool, swallowingClicks: Bool) -> Bool {
        guard !isOwn else { return false }
        return (engaged && movementTypes.contains(type)) || (swallowingClicks && clickTypes.contains(type))
    }
}

extension CGEvent {
    /// Whether the app posted this event itself.
    var isOwn: Bool { EventFilter.isOwn(getIntegerValueField(.eventSourceUserData)) }
}
