import CoreGraphics
import Foundation
import PadglideCore

/// The keyboard shortcuts of the system, as set in System Settings → Keyboard.
enum SymbolicHotKeys {
    /// macOS writes an entry only after the user has changed something.
    private static let defaults: [Int: KeyStroke] = [
        64: KeyStroke(.code(49), .command),
        79: KeyStroke(.code(123), .control),
        81: KeyStroke(.code(124), .control),
    ]
    /// Stands in place of a key code or a character that is not set.
    private static let notSet: UInt16 = 0xFFFF

    static func read(_ id: Int) -> (stroke: KeyStroke, isEnabled: Bool) {
        let preferences = UserDefaults(suiteName: "com.apple.symbolichotkeys")
        return entry(id, in: preferences?.dictionary(forKey: "AppleSymbolicHotKeys") ?? [:])
    }

    static func entry(_ id: Int, in all: [String: Any]) -> (stroke: KeyStroke, isEnabled: Bool) {
        let entry = all[String(id)] as? [String: Any]
        let isEnabled = (entry?["enabled"] as? NSNumber)?.boolValue ?? true
        let value = entry?["value"] as? [String: Any]
        // Character, key code, modifier flags.
        guard let parameters = value?["parameters"] as? [NSNumber], parameters.count >= 3 else {
            guard let stroke = defaults[id] else { return (KeyStroke(.code(notSet)), false) }
            return (stroke, isEnabled)
        }
        let keyCode = parameters[1].uint16Value
        let modifiers = ModifierSet(eventFlags: CGEventFlags(rawValue: parameters[2].uint64Value))
        return (KeyStroke(.code(keyCode), modifiers), isEnabled && keyCode != notSet)
    }
}
