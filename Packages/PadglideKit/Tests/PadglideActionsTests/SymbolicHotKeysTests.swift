import PadglideCore
import Testing
@testable import PadglideActions

struct SymbolicHotKeysTests {
    private func entry(enabled: Bool, _ parameters: [Int]) -> [String: Any] {
        ["enabled": enabled, "value": ["type": "standard", "parameters": parameters]]
    }

    @Test(arguments: [
        (64, KeyStroke(.code(49), .command)),
        (79, KeyStroke(.code(123), .control)),
        (81, KeyStroke(.code(124), .control)),
    ])
    func missingEntryMeansTheDefault(id: Int, stroke: KeyStroke) {
        let hotKey = SymbolicHotKeys.entry(id, in: [:])
        #expect(hotKey.stroke == stroke)
        #expect(hotKey.isEnabled)
    }

    @Test func changedEntryIsRead() {
        // ⌥⇧ and the fn flag that arrow keys come with.
        let hotKey = SymbolicHotKeys.entry(79, in: ["79": entry(enabled: true, [65535, 123, 0x80_0000 | 0x8_0000 | 0x2_0000])])
        #expect(hotKey.stroke == KeyStroke(.code(123), [.option, .shift]))
        #expect(hotKey.isEnabled)
    }

    @Test func switchedOffEntryKeepsItsStroke() {
        let hotKey = SymbolicHotKeys.entry(64, in: ["64": entry(enabled: false, [32, 49, 0x10_0000])])
        #expect(hotKey.stroke == KeyStroke(.code(49), .command))
        #expect(!hotKey.isEnabled)
    }

    @Test func switchedOffEntryWithoutValues() {
        let hotKey = SymbolicHotKeys.entry(64, in: ["64": ["enabled": false]])
        #expect(hotKey.stroke == KeyStroke(.code(49), .command))
        #expect(!hotKey.isEnabled)
    }

    @Test func entryWithoutKeyCannotBePressed() {
        #expect(!SymbolicHotKeys.entry(64, in: ["64": entry(enabled: true, [65535, 65535, 0])]).isEnabled)
        #expect(!SymbolicHotKeys.entry(9999, in: [:]).isEnabled)
    }
}
