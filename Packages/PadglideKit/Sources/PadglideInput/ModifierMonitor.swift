import AppKit
import PadglideCore

/// Reports the held modifiers, key presses while there are any, and the mouse button. Only listens, and never to
/// the app's own events.
public final class ModifierMonitor: InputMonitoring {
    /// In front of the `EventSuppressor`: the engine has to hear of every click, also of one that is dropped.
    /// It might be a physical one, and that must never trigger anything. The price: if the click that macOS makes
    /// out of a tap comes after the finger of a quick second tap has landed, that second tap is lost.
    static let placement = CGEventTapPlacement.headInsertEventTap

    /// Always called on the main thread.
    public var onInput: ((EngineInput) -> Void)?

    private var tap: EventTap?
    private var translator = InputTranslator()

    public init() {}

    /// Returns whether it is listening; `false` without the Accessibility permission.
    /// Reports the modifiers that are held at that moment.
    @discardableResult
    public func start() -> Bool {
        guard tap == nil else { return true }
        tap = EventTap(
            types: InputTranslator.types, placement: Self.placement, isListenOnly: true
        ) { [weak self] _, event in
            guard let self else { return true }
            if let input = translator.translate(event) { onInput?(input) }
            return true
        }
        guard let tap else { return false }
        tap.onInterruption = { [weak self] in
            guard let self else { return }
            report(translator.catchUp(flags: Self.currentFlags, pressedButtons: NSEvent.pressedMouseButtons))
        }
        tap.isEnabled = true
        report(translator.begin(flags: Self.currentFlags, pressedButtons: NSEvent.pressedMouseButtons))
        return true
    }

    public func stop() {
        tap = nil
    }

    public func correct(_ modifiers: ModifierSet) {
        translator.correct(modifiers)
    }

    private func report(_ inputs: [EngineInput]) {
        inputs.forEach { onInput?($0) }
    }

    private static var currentFlags: CGEventFlags { CGEventSource.flagsState(.combinedSessionState) }
}

/// Turns events into inputs for the engine, which wants to hear about changes only.
struct InputTranslator {
    /// Left, right and other buttons, key-down and modifier changes.
    static let types: Set<UInt32> = [1, 2, 3, 4, 25, 26, 10, 12]

    private var modifiers: ModifierSet = []
    /// One bit per button, as in `NSEvent.pressedMouseButtons`.
    private var pressedButtons = 0

    init() {}

    mutating func translate(_ event: CGEvent) -> EngineInput? {
        guard !event.isOwn else { return nil }
        let button = 1 << Int(event.getIntegerValueField(.mouseEventButtonNumber))
        switch event.type {
        case .flagsChanged:
            return update(modifiers: EventFilter.modifierSet(from: event.flags))
        case .keyDown:
            // Only locks the recognition while modifiers are held. Otherwise it is nobody's business.
            return modifiers.isEmpty ? nil : .keyDown
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            pressedButtons |= button
            return .mouseButton(isDown: true)
        case .leftMouseUp, .rightMouseUp, .otherMouseUp:
            return update(pressedButtons: pressedButtons & ~button)
        default:
            return nil
        }
    }

    /// The inputs that lead from the last known state to the given one.
    mutating func catchUp(flags: CGEventFlags, pressedButtons: Int) -> [EngineInput] {
        [
            update(modifiers: EventFilter.modifierSet(from: flags)),
            update(pressedButtons: pressedButtons),
        ].compactMap { $0 }
    }

    /// Like `catchUp`, but reports the modifiers in any case.
    mutating func begin(flags: CGEventFlags, pressedButtons: Int) -> [EngineInput] {
        modifiers = EventFilter.modifierSet(from: flags)
        return [.modifiers(modifiers)] + catchUp(flags: flags, pressedButtons: pressedButtons)
    }

    /// The state is known from elsewhere, so there is nothing to report.
    mutating func correct(_ modifiers: ModifierSet) {
        self.modifiers = modifiers
    }

    private mutating func update(modifiers new: ModifierSet) -> EngineInput? {
        guard new != modifiers else { return nil }
        modifiers = new
        return .modifiers(new)
    }

    /// The engine knows only one button: it is down as long as any is.
    private mutating func update(pressedButtons new: Int) -> EngineInput? {
        defer { pressedButtons = new }
        guard (new == 0) != (pressedButtons == 0) else { return nil }
        return .mouseButton(isDown: new != 0)
    }
}
