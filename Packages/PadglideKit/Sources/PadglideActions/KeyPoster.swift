import AppKit
import Carbon.HIToolbox
import PadglideCore

/// Posts key presses, scrolling and text as artificial events.
final class KeyPoster: NSObject, KeyPosting {
    /// macOS drops what goes beyond this number of UTF-16 units in one event.
    private static let textLimit = 20
    private static let returnKey: UInt16 = 36
    private static let arrowKeys: ClosedRange<UInt16> = 123...126
    private static let functionAndPageKeys: Set<UInt16> = [
        122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111,  // F1 to F12
        105, 107, 113, 106, 64, 79, 80, 90,  // F13 to F20
        115, 119, 116, 121,  // Home, End, Page Up, Page Down
    ]
    private static let modifierKeys: [(modifier: ModifierSet, keyCode: UInt16)] = [
        (.command, 55), (.shift, 56), (.option, 58), (.control, 59),
    ]

    /// Private, so that the modifier keys the user holds do not get into the events.
    private let source = CGEventSource(stateID: .privateState)
    private let readLayout: () -> KeyCodeResolver
    private let send: (CGEvent) -> Void
    private var resolver: KeyCodeResolver
    private var heldModifiers: ModifierSet = []

    override convenience init() {
        self.init(readLayout: KeyCodeResolver.current, send: { $0.post(tap: .cghidEventTap) })
        // Without `deliverImmediately` the notice would wait until the app is active, which a menu bar app hardly
        // ever is.
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(layoutDidChange),
            name: Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil,
            suspensionBehavior: .deliverImmediately
        )
    }

    init(readLayout: @escaping () -> KeyCodeResolver, send: @escaping (CGEvent) -> Void) {
        self.readLayout = readLayout
        self.send = send
        resolver = readLayout()
    }

    deinit { DistributedNotificationCenter.default().removeObserver(self) }

    @objc func layoutDidChange() {
        resolver = readLayout()
    }

    func press(_ stroke: KeyStroke) {
        let (keyCode, modifiers, override) = resolver.resolve(stroke)
        pressKey(keyCode, modifiers: modifiers, text: override.map { String($0) })
    }

    func setModifierHeld(_ modifier: ModifierSet, _ held: Bool) {
        for (single, keyCode) in Self.modifierKeys where modifier.contains(single) {
            if held { heldModifiers.insert(single) } else { heldModifiers.remove(single) }
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: held) else { continue }
            event.flags = heldModifiers.eventFlags
            post(event)
        }
    }

    func mediaKey(_ key: MediaKey) {
        // The numbers of NX_KEYTYPE_PLAY, NX_KEYTYPE_NEXT and NX_KEYTYPE_PREVIOUS.
        let code = switch key {
        case .playPause: 16
        case .next: 17
        case .previous: 18
        }
        for state in [0xA, 0xB] {  // down, up
            let event = NSEvent.otherEvent(
                with: .systemDefined, location: .zero, modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)),
                timestamp: 0, windowNumber: 0, context: nil,
                subtype: 8,  // NX_SUBTYPE_AUX_CONTROL_BUTTONS
                data1: code << 16 | state << 8, data2: -1
            )?.cgEvent
            guard let event else { continue }
            event.setSource(source)
            post(event)
        }
    }

    func scroll(dx: Int32, dy: Int32) {
        guard let event = CGEvent(
            scrollWheelEvent2Source: source, units: .pixel, wheelCount: 2, wheel1: dy, wheel2: dx, wheel3: 0
        ) else { return }
        // Apps zoom instead of scrolling if ⌘ is held.
        event.flags = []
        post(event)
    }

    func type(_ text: String) {
        var chunk = ""
        func flush() {
            guard !chunk.isEmpty else { return }
            pressKey(0, modifiers: [], text: chunk)
            chunk = ""
        }
        for character in text {
            if character.isNewline {
                flush()
                pressKey(Self.returnKey, modifiers: [])
                continue
            }
            if chunk.utf16.count + character.utf16.count > Self.textLimit { flush() }
            chunk.append(character)
        }
        flush()
    }

    // MARK: Events

    /// Presses a key and lets it go. `text` replaces what the key types.
    private func pressKey(_ keyCode: UInt16, modifiers: ModifierSet, text: String? = nil) {
        for isDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: isDown) else { continue }
            event.flags = modifiers.eventFlags
            // The keys of a real keyboard send these too. Without them, ⌃← does not reach the system.
            if Self.arrowKeys.contains(keyCode) { event.flags.formUnion([.maskSecondaryFn, .maskNumericPad]) }
            if Self.functionAndPageKeys.contains(keyCode) { event.flags.insert(.maskSecondaryFn) }
            if let text {
                let units = Array(text.utf16)
                event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            }
            post(event)
        }
    }

    /// The only way out: whatever is posted carries the marker.
    private func post(_ event: CGEvent) {
        event.setIntegerValueField(.eventSourceUserData, value: SyntheticMarker.value)
        send(event)
    }
}

extension ModifierSet {
    private static let flags: [(modifier: ModifierSet, flag: CGEventFlags)] = [
        (.command, .maskCommand), (.option, .maskAlternate), (.control, .maskControl), (.shift, .maskShift),
    ]

    var eventFlags: CGEventFlags {
        Self.flags.reduce(into: []) { if contains($1.modifier) { $0.insert($1.flag) } }
    }

    /// Ignores fn, caps lock and the numeric pad.
    init(eventFlags: CGEventFlags) {
        self = Self.flags.reduce(into: []) { if eventFlags.contains($1.flag) { $0.insert($1.modifier) } }
    }
}
