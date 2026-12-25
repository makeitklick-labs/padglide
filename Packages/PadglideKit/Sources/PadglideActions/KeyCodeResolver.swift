import Carbon.HIToolbox
import PadglideCore

/// Finds the key to press for a stroke.
///
/// Shortcuts are meant by character: "undo" is the key that types Z, wherever the keyboard layout has it.
public struct KeyCodeResolver {
    /// For characters that no key types by itself. Not a key on any keyboard.
    private static let noKey: UInt16 = 0xFF

    private let layout: [Character: (keyCode: UInt16, modifiers: ModifierSet)]

    /// Takes for each character its key and the modifier keys that it takes to type it.
    public init(layout: [Character: (keyCode: UInt16, modifiers: ModifierSet)]) {
        self.layout = layout
    }

    /// `unicodeOverride` is the character that the key press has to bring along, because the key does not type it.
    public func resolve(_ stroke: KeyStroke) -> (keyCode: UInt16, modifiers: ModifierSet, unicodeOverride: Character?) {
        switch stroke.key {
        case let .character(character):
            if let entry = layout[character], entry.modifiers.isEmpty {
                return (entry.keyCode, stroke.modifiers, nil)
            }
            // The modifier keys that the character needs would change the shortcut.
            return (Self.ansi[character] ?? Self.noKey, stroke.modifiers, character)
        case let .code(code): return (code, stroke.modifiers, nil)
        case .left: return (123, stroke.modifiers, nil)
        case .right: return (124, stroke.modifiers, nil)
        case .down: return (125, stroke.modifiers, nil)
        case .up: return (126, stroke.modifiers, nil)
        case .tab: return (48, stroke.modifiers, nil)
        case .space: return (49, stroke.modifiers, nil)
        case .escape: return (53, stroke.modifiers, nil)
        case .f11: return (103, stroke.modifiers, nil)
        }
    }

    /// What is printed on the key, for showing a shortcut.
    public func name(of keyCode: UInt16) -> String {
        if let name = Self.names[keyCode] { return name }
        let typed = layout.first { $0.value.keyCode == keyCode && $0.value.modifiers.isEmpty }?.key
        guard let typed else { return "#\(keyCode)" }
        let uppercase = typed.uppercased()
        return uppercase.count == 1 ? uppercase : String(typed)
    }

    /// Keys that type nothing visible, and the numeric pad.
    private static let names: [UInt16: String] = [
        36: "↩", 48: "⇥", 49: "␣", 51: "⌫", 53: "⎋", 71: "⌧", 76: "⌅", 114: "?⃝", 115: "↖", 116: "⇞", 117: "⌦",
        119: "↘", 121: "⇟", 123: "←", 124: "→", 125: "↓", 126: "↑",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10",
        103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18", 80: "F19",
        90: "F20",
        65: ".", 67: "*", 69: "+", 75: "/", 78: "-", 81: "=",
        82: "0", 83: "1", 84: "2", 85: "3", 86: "4", 87: "5", 88: "6", 89: "7", 91: "8", 92: "9",
    ]

    /// Key codes of the US keyboard.
    private static let ansi: [Character: UInt16] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12, "w": 13,
        "e": 14, "r": 15, "y": 16, "t": 17, "o": 31, "u": 32, "i": 34, "p": 35, "l": 37, "j": 38, "k": 40, "n": 45,
        "m": 46,
        "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "9": 25, "7": 26, "8": 28, "0": 29,
        "=": 24, "+": 24, "-": 27, "]": 30, "[": 33, "'": 39, ";": 41, "\\": 42, ",": 43, "/": 44, ".": 47, "`": 50,
    ]
}

// MARK: - The active keyboard layout

extension KeyCodeResolver {
    /// Reads the active keyboard layout. Only on the main thread; macOS insists on it.
    public static func current() -> KeyCodeResolver {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else {
            return KeyCodeResolver(layout: [:])
        }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        let keyboardType = UInt32(LMGetKbdType())
        let layout = data.withUnsafeBytes { bytes in
            guard let keyboard = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress else {
                return [Character: (keyCode: UInt16, modifiers: ModifierSet)]()
            }
            return readLayout { translate($0, $1, keyboard: keyboard, type: keyboardType) }
        }
        return KeyCodeResolver(layout: layout)
    }

    /// Asks for every key what it types. If several keys type a character, the one with the fewest modifiers wins.
    static func readLayout(
        _ translate: (UInt16, ModifierSet) -> String?
    ) -> [Character: (keyCode: UInt16, modifiers: ModifierSet)] {
        var layout: [Character: (keyCode: UInt16, modifiers: ModifierSet)] = [:]
        for modifiers in [[], .shift, .option, [.option, .shift]] as [ModifierSet] {
            for keyCode in UInt16(0)..<128 where !numericPad.contains(keyCode) {
                guard let text = translate(keyCode, modifiers), text.count == 1, let character = text.first,
                      !character.unicodeScalars.contains(where: { $0.properties.generalCategory == .control }),
                      layout[character] == nil else { continue }
                layout[character] = (keyCode, modifiers)
            }
        }
        return layout
    }

    /// Not every keyboard has these keys, and shortcuts do not always accept them.
    private static let numericPad: Set<UInt16> = [
        65, 67, 69, 71, 75, 76, 78, 81, 82, 83, 84, 85, 86, 87, 88, 89, 91, 92, 95,
    ]

    private static func translate(
        _ keyCode: UInt16,
        _ modifiers: ModifierSet,
        keyboard: UnsafePointer<UCKeyboardLayout>,
        type: UInt32
    ) -> String? {
        var state: UInt32 = 0
        if modifiers.contains(.shift) { state |= UInt32(shiftKey >> 8) }
        if modifiers.contains(.option) { state |= UInt32(optionKey >> 8) }
        var deadKeyState: UInt32 = 0
        var units = [UniChar](repeating: 0, count: 4)
        var length = 0
        let status = UCKeyTranslate(
            keyboard, keyCode, UInt16(kUCKeyActionDown), state, type,
            OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeyState, units.count, &length, &units
        )
        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: units, count: length)
    }
}
