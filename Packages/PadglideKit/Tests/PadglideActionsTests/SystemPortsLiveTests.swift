import AppKit
import PadglideCore
import Testing
@testable import PadglideActions

/// Against the real system. What a test changes for a moment, it puts back.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["PADGLIDE_SYSTEM_TESTS"] == "1"))
struct SystemPortsLiveTests {
    @Test func volumeSetAndRestore() async throws {
        let audio = AudioControl()
        print("Muted: \(String(describing: audio.isMuted))")
        try await setAndRestore("Volume", read: { audio.volume }, set: audio.setVolume)
    }

    @Test func displayBrightnessSetAndRestore() async throws {
        let brightness = BrightnessControl()
        try await setAndRestore("Display", read: { brightness.display }, set: brightness.setDisplay)
    }

    @Test func keyboardBrightnessSetAndRestore() async throws {
        let brightness = BrightnessControl()
        try await setAndRestore("Keyboard", read: { brightness.keyboard }, set: brightness.setKeyboard)
    }

    /// With the lid closed macOS keeps the backlight dark, and this fails.
    @Test func keyboardBrightnessComesOnFromOff() async throws {
        let brightness = BrightnessControl()
        let before = try #require(brightness.keyboard, "Keyboard cannot be read")
        defer { _ = brightness.setKeyboard(before) }

        #expect(brightness.setKeyboard(0))
        try await Task.sleep(for: .milliseconds(400))
        #expect(brightness.keyboard == 0)

        #expect(brightness.setKeyboard(0.3))
        try await Task.sleep(for: .milliseconds(400))
        let after = try #require(brightness.keyboard)
        print("Keyboard from off: set 0.3, read \(after)")
        #expect(abs(after - 0.3) < 0.05)
    }

    /// Presses ⌃F18, which nothing listens to, while ⌘ is held. ⌘ is held artificially, because nobody is there
    /// to do it.
    @Test func markedKeyArrivesWithExactModifiers() async throws {
        var arrived: [(type: CGEventType, keyCode: Int64, modifiers: ModifierSet)] = []
        let tap = try #require(MarkedEventTap { type, event in
            let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
            arrived.append((type, keyCode, ModifierSet(eventFlags: event.flags)))
        }, "No event tap. Accessibility granted: \(AXIsProcessTrusted())")
        defer { tap.stop() }

        let poster = KeyPoster()
        poster.setModifierHeld(.command, true)
        poster.press(KeyStroke(.code(79), .control))
        poster.setModifierHeld(.command, false)
        try await Task.sleep(for: .milliseconds(300))

        print("Arrived: \(arrived.map { "\($0.type.rawValue)/\($0.keyCode)/\($0.modifiers.symbols)" })")
        #expect(arrived.map(\.type) == [.flagsChanged, .keyDown, .keyUp, .flagsChanged])
        #expect(arrived.map(\.keyCode) == [55, 79, 79, 55])
        #expect(arrived.map(\.modifiers) == [.command, .control, .control, []])
    }

    @Test func currentLayoutResolvesLetterZ() throws {
        let resolved = KeyCodeResolver.current().resolve(KeyStroke(.character("z"), .command))
        print("Z: key \(resolved.keyCode), override \(String(describing: resolved.unicodeOverride))")
        #expect(resolved.unicodeOverride == nil)
        // The key really types a z, according to macOS.
        let event = try #require(CGEvent(keyboardEventSource: nil, virtualKey: resolved.keyCode, keyDown: true))
        event.flags = []
        #expect(NSEvent(cgEvent: event)?.characters == "z")
    }

    private func setAndRestore(_ name: String, read: () -> Double?, set: (Double) -> Bool) async throws {
        let before = try #require(read(), "\(name) cannot be read")
        defer { _ = set(before) }
        let target = before > 0.5 ? before - 0.1 : before + 0.1
        #expect(set(target))
        try await Task.sleep(for: .milliseconds(400))
        let after = try #require(read())
        #expect(set(before))
        try await Task.sleep(for: .milliseconds(400))
        let restored = try #require(read())
        print("\(name): before \(before), set \(target), read \(after), restored \(restored)")
        #expect(abs(after - target) < 0.03)
        #expect(abs(restored - before) < 0.03)
    }
}

/// Listens to key events that carry the app's marker.
private final class MarkedEventTap {
    private let handler: (CGEventType, CGEvent) -> Void
    private var port: CFMachPort?

    init?(handler: @escaping (CGEventType, CGEvent) -> Void) {
        self.handler = handler
        // Without this check, macOS would ask for a permission.
        guard AXIsProcessTrusted() else { return nil }
        let types: [CGEventType] = [.keyDown, .keyUp, .flagsChanged]
        port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
            eventsOfInterest: types.reduce(0) { $0 | (1 << CGEventMask($1.rawValue)) },
            callback: { _, type, event, context in
                if event.getIntegerValueField(.eventSourceUserData) == SyntheticMarker.value, let context {
                    Unmanaged<MarkedEventTap>.fromOpaque(context).takeUnretainedValue().handler(type, event)
                }
                return Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        )
        guard let port else { return nil }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, port, 0), .commonModes)
    }

    func stop() {
        guard let port else { return }
        CFMachPortInvalidate(port)
    }
}
