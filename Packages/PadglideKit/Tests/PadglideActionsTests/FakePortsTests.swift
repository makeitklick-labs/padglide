import PadglideCore
import Testing
@testable import PadglideActions

/// The tests of the actions compare with these lines.
struct FakePortsTests {
    private let fake = FakePorts()

    @Test func logsKeysInOrder() {
        let keys = fake.ports.keys
        keys.press(KeyStroke(.character("z"), .command))
        keys.press(KeyStroke(.tab, .control))
        keys.press(KeyStroke(.space, .command))
        keys.press(KeyStroke(.code(20), [.command, .shift]))
        keys.setModifierHeld(.command, true)
        keys.setModifierHeld(.command, false)
        keys.mediaKey(.playPause)
        keys.scroll(dx: 0, dy: 200)
        keys.type("Grüße 👋")
        #expect(fake.log == [
            "press ⌘z", "press ⌃⇥", "press ⌘space", "press ⇧⌘#20", "hold ⌘", "release ⌘", "media playPause",
            "scroll 0 200", "type Grüße 👋",
        ])
    }

    @Test func allPortsShareOneLog() {
        let ports = fake.ports
        #expect(ports.audio.setVolume(0.62))
        #expect(ports.audio.setMuted(true))
        #expect(ports.brightness.setDisplay(1))
        #expect(ports.brightness.setKeyboard(0.25))
        #expect(ports.system.open(path: "/a b"))
        #expect(ports.media.setPosition(70))
        #expect(ports.media.setPosition(70.5))
        #expect(fake.log == [
            "volume 0.62", "mute true", "display 1.00", "keyboard 0.25", "open path /a b", "position 70", "position 70.5",
        ])
        #expect(ports.audio.volume == 0.62)
        #expect(ports.media.state()?.position == 70.5)
    }

    @Test func failingCallIsLoggedAndChangesNothing() {
        fake.audio.setVolumeWorks = false
        #expect(!fake.ports.audio.setVolume(0.9))
        #expect(fake.audio.volume == 0.5)
        #expect(fake.log == ["volume 0.90"])
    }
}
