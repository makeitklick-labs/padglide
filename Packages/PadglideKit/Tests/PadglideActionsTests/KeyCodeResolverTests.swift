import PadglideCore
import Testing
@testable import PadglideActions

struct KeyCodeResolverTests {
    @Test func ansiLayoutMapsZToSix() {
        let resolved = KeyCodeResolver(layout: ["z": (6, [])]).resolve(KeyStroke(.character("z"), .command))
        #expect(resolved.keyCode == 6)
        #expect(resolved.modifiers == .command)
        #expect(resolved.unicodeOverride == nil)
    }

    @Test func germanLayoutMapsZToSixteen() {
        let resolver = KeyCodeResolver(layout: ["z": (16, []), "y": (6, [])])
        let resolved = resolver.resolve(KeyStroke(.character("z"), .command))
        #expect(resolved.keyCode == 16)
        #expect(resolved.modifiers == .command)
        #expect(resolved.unicodeOverride == nil)
    }

    @Test func characterNeedingOptionFallsBackToAnsiWithOverride() {
        let resolver = KeyCodeResolver(layout: ["[": (23, .option)])
        let resolved = resolver.resolve(KeyStroke(.character("["), .command))
        #expect(resolved.keyCode == 33)
        #expect(resolved.modifiers == [.command])
        #expect(resolved.unicodeOverride == "[")
    }

    /// As on a Cyrillic layout.
    @Test(arguments: [("z", 6), ("5", 23), ("+", 24), ("-", 27), ("[", 33), ("]", 30)] as [(Character, UInt16)])
    func missingCharacterFallsBackToAnsiWithOverride(character: Character, keyCode: UInt16) {
        let resolved = KeyCodeResolver(layout: [:]).resolve(KeyStroke(.character(character), .command))
        #expect(resolved.keyCode == keyCode)
        #expect(resolved.modifiers == .command)
        #expect(resolved.unicodeOverride == character)
    }

    @Test func characterOnNoKeyboardIsStillPassedOn() {
        let resolved = KeyCodeResolver(layout: [:]).resolve(KeyStroke(.character("é"), .command))
        #expect(resolved.keyCode == 0xFF)
        #expect(resolved.unicodeOverride == "é")
    }

    @Test func codeKeysPassThrough() {
        let resolver = KeyCodeResolver(layout: ["z": (16, [])])
        let resolved = resolver.resolve(KeyStroke(.code(6), [.command, .shift]))
        #expect(resolved.keyCode == 6)
        #expect(resolved.modifiers == [.command, .shift])
        #expect(resolved.unicodeOverride == nil)
    }

    @Test(arguments: [
        (.left, 123), (.right, 124), (.down, 125), (.up, 126),
        (.tab, 48), (.space, 49), (.escape, 53), (.f11, 103),
    ] as [(Key, UInt16)])
    func arrowsMapToFixedCodes(key: Key, keyCode: UInt16) {
        let resolved = KeyCodeResolver(layout: [:]).resolve(KeyStroke(key, .control))
        #expect(resolved.keyCode == keyCode)
        #expect(resolved.modifiers == .control)
        #expect(resolved.unicodeOverride == nil)
    }

    @Test func layoutPrefersTheKeyWithoutModifiers() {
        // "+" is on shift at key 24 and by itself at the higher key 30.
        let layout = KeyCodeResolver.readLayout { keyCode, modifiers in
            switch (keyCode, modifiers) {
            case (24, .shift), (30, []): "+"
            case (23, .option), (22, [.option, .shift]): "["
            default: nil
            }
        }
        #expect(layout.count == 2)
        #expect(layout["+"]?.keyCode == 30)
        #expect(layout["+"]?.modifiers == [])
        #expect(layout["["]?.keyCode == 23)
        #expect(layout["["]?.modifiers == .option)
    }

    @Test func layoutLeavesOutTheNumericPadAndControlCharacters() {
        let layout = KeyCodeResolver.readLayout { keyCode, modifiers in
            switch (keyCode, modifiers) {
            case (69, []): "+"
            case (36, []): "\r"
            case (122, []): "\u{10}"
            case (6, []): "z"
            default: nil
            }
        }
        #expect(Set(layout.keys) == ["z"])
    }

    @Test func namesAKeyAfterWhatItTypes() {
        let resolver = KeyCodeResolver(layout: ["z": (16, []), "Z": (16, .shift), "ß": (27, []), "?": (27, .shift)])
        #expect(resolver.name(of: 16) == "Z")
        // Uppercase would be "SS".
        #expect(resolver.name(of: 27) == "ß")
    }

    @Test(arguments: [(36, "↩"), (48, "⇥"), (49, "␣"), (51, "⌫"), (53, "⎋"), (117, "⌦"), (123, "←"), (126, "↑"),
                      (122, "F1"), (111, "F12"), (83, "1"), (200, "#200")] as [(UInt16, String)])
    func namesKeysThatTypeNothing(keyCode: UInt16, name: String) {
        #expect(KeyCodeResolver(layout: [:]).name(of: keyCode) == name)
    }
}
