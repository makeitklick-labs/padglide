import AppKit
import PadglideCore
import Testing
@testable import PadglideActions

@MainActor
struct KeyPosterTests {
    private final class Outbox {
        var events: [CGEvent] = []
        var layout: [Character: (keyCode: UInt16, modifiers: ModifierSet)] = ["z": (16, [])]
    }

    private let outbox = Outbox()
    private let poster: KeyPoster
    private var events: [CGEvent] { outbox.events }

    init() {
        poster = KeyPoster(
            readLayout: { [outbox] in KeyCodeResolver(layout: outbox.layout) },
            send: { [outbox] in outbox.events.append($0) }
        )
    }

    @Test func everyEventIsMarkedAndFromAPrivateSource() {
        poster.press(KeyStroke(.character("z"), .command))
        poster.press(KeyStroke(.character("["), .command))
        poster.setModifierHeld(.command, true)
        poster.setModifierHeld(.command, false)
        poster.mediaKey(.playPause)
        poster.scroll(dx: 1, dy: 2)
        poster.type("a\nb")
        #expect(events.count == 15)
        let sharedStates = [CGEventSourceStateID.combinedSessionState, .hidSystemState].map { Int64($0.rawValue) }
        for event in events {
            #expect(event.getIntegerValueField(.eventSourceUserData) == SyntheticMarker.value)
            #expect(!sharedStates.contains(event.getIntegerValueField(.eventSourceStateID)))
        }
    }

    @Test func pressGoesDownAndUpWithExactlyTheGivenModifiers() {
        poster.press(KeyStroke(.tab, [.control, .shift]))
        #expect(events.map(\.type) == [.keyDown, .keyUp])
        #expect(events.map(\.keyCode) == [48, 48])
        #expect(events.allSatisfy { $0.flags == [.maskControl, .maskShift] })
    }

    @Test(arguments: [.left, .right, .up, .down, .code(124)] as [Key])
    func arrowsCarryFnAndNumericPad(key: Key) {
        poster.press(KeyStroke(key, .control))
        #expect(events.count == 2)
        #expect(events.allSatisfy { $0.flags == [.maskControl, .maskSecondaryFn, .maskNumericPad] })
    }

    /// F1 to F20, Home, End, Page Up and Page Down, as a real keyboard sends them.
    @Test(arguments: [
        122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90, 115, 119, 116, 121,
    ] as [UInt16])
    func functionAndPageKeysCarryFn(keyCode: UInt16) {
        poster.press(KeyStroke(.code(keyCode), .control))
        #expect(events.count == 2)
        #expect(events.allSatisfy { $0.flags == [.maskControl, .maskSecondaryFn] })
    }

    @Test(arguments: [.tab, .space, .escape, .character("z"), .code(36)] as [Key])
    func otherKeysDoNotCarryFn(key: Key) {
        poster.press(KeyStroke(key, .control))
        #expect(events.allSatisfy { $0.flags == .maskControl })
    }

    @Test func overrideReplacesTheCharacterOfTheKey() throws {
        poster.press(KeyStroke(.character("["), .command))
        #expect(events.map(\.keyCode) == [33, 33])
        #expect(events.map(\.text) == ["[", "["])
        // What the menus of other apps compare with.
        #expect(try #require(NSEvent(cgEvent: events[0])).charactersIgnoringModifiers == "[")
    }

    @Test func newLayoutIsUsedAfterTheChange() {
        outbox.layout = ["z": (6, [])]
        poster.press(KeyStroke(.character("z"), .command))
        poster.layoutDidChange()
        poster.press(KeyStroke(.character("z"), .command))
        #expect(events.map(\.keyCode) == [16, 16, 6, 6])
    }

    @Test func holdingModifiersChangesTheFlagsOnly() {
        poster.setModifierHeld([.command, .shift], true)
        poster.setModifierHeld([.command, .shift], false)
        #expect(events.allSatisfy { $0.type == .flagsChanged })
        #expect(events.map(\.keyCode) == [55, 56, 55, 56])
        #expect(events.map(\.flags) == [.maskCommand, [.maskCommand, .maskShift], .maskShift, []])
    }

    @Test(arguments: [(.playPause, 16), (.next, 17), (.previous, 18)] as [(MediaKey, Int)])
    func mediaKeysGoDownAndUp(key: MediaKey, code: Int) {
        poster.mediaKey(key)
        let decoded = events.compactMap(NSEvent.init(cgEvent:))
        #expect(decoded.map(\.type) == [.systemDefined, .systemDefined])
        #expect(decoded.map(\.subtype.rawValue) == [8, 8])
        #expect(decoded.map(\.data1) == [code << 16 | 0xA00, code << 16 | 0xB00])
    }

    @Test func scrollKeepsTheAxesApart() {
        poster.scroll(dx: -5, dy: 200)
        #expect(events.map(\.type) == [.scrollWheel])
        #expect(events[0].getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == 200)
        #expect(events[0].getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == -5)
        #expect(events[0].flags == [])
    }

    @Test func longTextIsSplitBetweenCharacters() {
        let text = "Grüße 👋🏽 an 👨‍👩‍👧‍👦 und alle anderen, die das hier lesen"
        poster.type(text)
        let chunks = events.filter { $0.type == .keyDown }.map(\.text)
        #expect(chunks.count > 1)
        #expect(chunks.allSatisfy { $0.utf16.count <= 20 })
        #expect(chunks.joined() == text)
        #expect(chunks.map(\.count).reduce(0, +) == text.count)
        #expect(events.allSatisfy { $0.flags == [] })
    }

    @Test func lineBreaksPressReturn() {
        poster.type("a\r\nb")
        #expect(events.map(\.keyCode) == [0, 0, 36, 36, 0, 0])
    }
}

private extension CGEvent {
    var keyCode: Int64 { getIntegerValueField(.keyboardEventKeycode) }

    var text: String {
        var units = [UniChar](repeating: 0, count: 64)
        var length = 0
        keyboardGetUnicodeString(maxStringLength: units.count, actualStringLength: &length, unicodeString: &units)
        return String(utf16CodeUnits: units, count: length)
    }
}
