import CoreGraphics
import Foundation
import PadglideCore
import Testing
@testable import PadglideInput

/// Builds events the way macOS delivers them. Nothing is posted.
func makeEvent(_ type: UInt32, flags: CGEventFlags = [], button: Int64 = 0, isOwn: Bool = false) throws -> CGEvent {
    let event = try #require(CGEvent(source: nil))
    event.type = try #require(CGEventType(rawValue: type))
    event.flags = flags
    event.setIntegerValueField(.mouseEventButtonNumber, value: button)
    if isOwn { event.setIntegerValueField(.eventSourceUserData, value: SyntheticMarker.value) }
    return event
}

struct InputTranslatorTests {
    private var translator = InputTranslator()

    @Test mutating func modifiersAreReportedOnlyWhenTheyChange() throws {
        #expect(translator.translate(try makeEvent(12, flags: .maskCommand)) == .modifiers(.command))
        #expect(translator.translate(try makeEvent(12, flags: [.maskCommand, .maskAlphaShift])) == nil)
        #expect(translator.translate(try makeEvent(12, flags: [.maskCommand, .maskSecondaryFn])) == nil)
        #expect(translator.translate(try makeEvent(12, flags: [.maskCommand, .maskShift])) == .modifiers([.command, .shift]))
        #expect(translator.translate(try makeEvent(12)) == .modifiers([]))
    }

    /// Without a modifier the engine has no use for it, and nobody else needs to hear of it.
    @Test mutating func keyDownIsReportedOnlyWhileAModifierIsHeld() throws {
        #expect(translator.translate(try makeEvent(10)) == nil)
        #expect(translator.translate(try makeEvent(12, flags: .maskCommand)) == .modifiers(.command))
        #expect(translator.translate(try makeEvent(10)) == .keyDown)
        #expect(translator.translate(try makeEvent(10)) == .keyDown)
        #expect(translator.translate(try makeEvent(11)) == nil)
        #expect(translator.translate(try makeEvent(12)) == .modifiers([]))
        #expect(translator.translate(try makeEvent(10)) == nil)
    }

    /// The session has learned from the system that ⌘ is up. When it goes down again, that has to be news.
    @Test mutating func pressAfterACorrectionIsReported() throws {
        #expect(translator.translate(try makeEvent(12, flags: .maskCommand)) == .modifiers(.command))
        translator.correct([])
        #expect(translator.translate(try makeEvent(10)) == nil)
        #expect(translator.translate(try makeEvent(12, flags: .maskCommand)) == .modifiers(.command))
    }

    @Test(arguments: [(1, 2, 0), (3, 4, 1), (25, 26, 2)] as [(UInt32, UInt32, Int64)])
    mutating func everyButtonIsReported(down: UInt32, up: UInt32, button: Int64) throws {
        #expect(translator.translate(try makeEvent(down, button: button)) == .mouseButton(isDown: true))
        #expect(translator.translate(try makeEvent(up, button: button)) == .mouseButton(isDown: false))
    }

    /// The engine knows only one button. A right click during a drag must not make it think the drag is over.
    @Test mutating func buttonsAreUpOnlyWhenTheLastOneIs() throws {
        #expect(translator.translate(try makeEvent(1, button: 0)) == .mouseButton(isDown: true))
        #expect(translator.translate(try makeEvent(3, button: 1)) == .mouseButton(isDown: true))
        #expect(translator.translate(try makeEvent(4, button: 1)) == nil)
        #expect(translator.translate(try makeEvent(2, button: 0)) == .mouseButton(isDown: false))
    }

    @Test mutating func ownEventsNeitherReportNorChangeAnything() throws {
        #expect(translator.translate(try makeEvent(12, flags: .maskCommand)) == .modifiers(.command))
        for type in [1, 2, 3, 4, 10, 11, 12, 25, 26] as [UInt32] {
            #expect(translator.translate(try makeEvent(type, flags: .maskControl, isOwn: true)) == nil)
        }
        // The held ⌘ is still known, so the real event brings no news.
        #expect(translator.translate(try makeEvent(12, flags: .maskCommand)) == nil)
    }

    /// After events were missed, only what really changed is reported.
    @Test mutating func catchingUpReportsChanges() throws {
        #expect(translator.catchUp(flags: .maskCommand, pressedButtons: 1) == [.modifiers(.command), .mouseButton(isDown: true)])
        #expect(translator.catchUp(flags: .maskCommand, pressedButtons: 1) == [])
        #expect(translator.catchUp(flags: [], pressedButtons: 0) == [.modifiers([]), .mouseButton(isDown: false)])
    }

    @Test mutating func startAlwaysReportsTheModifiers() {
        #expect(translator.begin(flags: [], pressedButtons: 0) == [.modifiers([])])
        #expect(translator.begin(flags: .maskCommand, pressedButtons: 0) == [.modifiers(.command)])
        #expect(translator.begin(flags: .maskCommand, pressedButtons: 0) == [.modifiers(.command)])
    }
}

/// One after the other: they share the event stream and the list of taps.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["PADGLIDE_SYSTEM_TESTS"] == "1"))
struct InputSystemTests {
    @Test func monitorIgnoresMarkedKeyPress() async throws {
        var inputs: [EngineInput] = []
        let monitor = ModifierMonitor()
        monitor.onInput = {
            #expect(Thread.isMainThread)
            inputs.append($0)
        }
        try #require(monitor.start(), "No event tap. Accessibility granted: \(Permissions.isAccessibilityGranted)")
        defer { monitor.stop() }
        #expect(inputs.count == 1)
        guard case .modifiers = inputs.first else {
            Issue.record("The start did not report the modifiers but \(inputs)")
            return
        }

        // Proves that the key press came by at all; otherwise the silence of the monitor would mean nothing.
        var markedKeyDowns = 0
        let witness = EventTap(types: [10], placement: .tailAppendEventTap, isListenOnly: true) { _, event in
            if isMarkedF18(event) { markedKeyDowns += 1 }
            return true
        }
        try #require(witness != nil)
        witness?.isEnabled = true
        defer { witness?.isEnabled = false }

        try await postMarkedF18()

        #expect(markedKeyDowns == 1)
        #expect(!inputs.contains(.keyDown))
        #expect(inputs.count == 1)
        expectNoModifierLeft()
    }

    /// The engine has to hear of a click even if the suppressor drops it, no matter which tap was created first.
    /// Shown with a key, because clicks must not be posted. The list of taps that macOS keeps does not help:
    /// its order is not the one in which events pass.
    @Test(arguments: [true, false])
    func monitorSeesWhatTheSuppressorDrops(isMonitorFirst: Bool) async throws {
        var passed: [String] = []
        func makeMonitorTap() -> EventTap? {
            EventTap(types: [10, 11], placement: ModifierMonitor.placement, isListenOnly: true) { type, event in
                if type == .keyDown, isMarkedF18(event) { passed.append("monitor") }
                return true
            }
        }
        func makeSuppressorTap() -> EventTap? {
            EventTap(types: [10, 11], placement: EventSuppressor.placement, isListenOnly: false) { type, event in
                guard isMarkedF18(event) else { return true }
                if type == .keyDown { passed.append("suppressor") }
                return false
            }
        }
        let taps = isMonitorFirst
            ? [makeMonitorTap(), makeSuppressorTap()]
            : [makeSuppressorTap(), makeMonitorTap()]
        for tap in taps { try #require(tap).isEnabled = true }
        defer { taps.forEach { $0?.isEnabled = false } }

        try await postMarkedF18()
        #expect(passed == ["monitor", "suppressor"])
        expectNoModifierLeft()
    }

    /// macOS creates taps switched on, so each is switched off at first, and the notice of that comes later, when the
    /// tap is on again. Nothing was missed then.
    @Test func switchingOnIsNoInterruption() async throws {
        let tap = try #require(EventTap(
            types: InputTranslator.types, placement: ModifierMonitor.placement, isListenOnly: true
        ) { _, _ in true })
        var interruptions = 0
        tap.onInterruption = { interruptions += 1 }
        tap.isEnabled = true
        try await Task.sleep(for: .milliseconds(300))
        #expect(interruptions == 0)
        tap.isEnabled = false
    }

    /// Asks macOS itself, because an active tap that stays on would delay all input when the app hangs.
    @Test func activeTapIsOffUntilSwitchedOn() throws {
        let types = EventFilter.movementTypes.union(EventFilter.clickTypes)
        var tap = EventTap(types: types, placement: .headInsertEventTap, isListenOnly: false) { _, _ in true }
        try #require(tap != nil, "No event tap. Accessibility granted: \(Permissions.isAccessibilityGranted)")
        #expect(activeTapStates() == [false])
        tap?.isEnabled = true
        #expect(activeTapStates() == [true])
        tap?.isEnabled = false
        #expect(activeTapStates() == [false])
        tap = nil
        #expect(activeTapStates().isEmpty)
    }

    /// Whether each of this process's active taps is switched on.
    private func activeTapStates() -> [Bool] {
        var count: UInt32 = 0
        CGGetEventTapList(0, nil, &count)
        var taps = [CGEventTapInformation](repeating: CGEventTapInformation(), count: Int(count))
        CGGetEventTapList(count, &taps, &count)
        return taps.prefix(Int(count))
            .filter { $0.tappingProcess == getpid() && $0.options == .defaultTap }
            .map(\.enabled)
    }

    @Test func actuatorOpens() {
        #expect(ActuatorHaptics() != nil)
    }

    /// Presses ⌃ with a key that does nothing, marked as the app's own, and waits until it has arrived.
    /// macOS then counts ⌃ as held until the next key event, so the same key follows without it. Not at once:
    /// whoever reads the tables in between has to see ⌃, or the tests would not notice.
    private func postMarkedF18() async throws {
        let source = CGEventSource(stateID: .privateState)
        for flags in [.maskControl, []] as [CGEventFlags] {
            for isDown in [true, false] {
                let event = try #require(CGEvent(keyboardEventSource: source, virtualKey: f18, keyDown: isDown))
                event.flags = flags
                event.setIntegerValueField(.eventSourceUserData, value: SyntheticMarker.value)
                event.post(tap: .cghidEventTap)
            }
            try await Task.sleep(for: .milliseconds(300))
        }
    }

    private func expectNoModifierLeft() {
        for table in [.hidSystemState, .combinedSessionState] as [CGEventSourceStateID] {
            #expect(EventFilter.modifierSet(from: CGEventSource.flagsState(table)) == [], "table \(table.rawValue)")
        }
    }
}

private let f18: CGKeyCode = 79

/// Only the press with ⌃, not the one that clears it.
private func isMarkedF18(_ event: CGEvent) -> Bool {
    event.isOwn && event.flags.contains(.maskControl) && event.getIntegerValueField(.keyboardEventKeycode) == Int64(f18)
}
