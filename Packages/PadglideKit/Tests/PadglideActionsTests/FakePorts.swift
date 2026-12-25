import Foundation
import PadglideCore
@testable import PadglideActions

// Stand-ins for all system access. Nothing here reaches the system.
//
// All five write into one shared log, `FakePorts.log`, in the order of the calls. One line per call:
//
//   press <symbols><key>      symbols in the order ⌃⌥⇧⌘; key is the character as given (lowercase by
//                             convention), ⇥, space, ⎋, ←, →, ↑, ↓, F11, or #<code> for `.code`
//   hold <symbols>            setModifierHeld(_, true)
//   release <symbols>         setModifierHeld(_, false)
//   media <case>              media playPause | media next | media previous
//   scroll <dx> <dy>
//   type <text>
//   volume <0.00>             two decimals, as are display and keyboard
//   mute <true|false>
//   display <0.00>
//   keyboard <0.00>
//   sleepDisplay
//   missionControl
//   coreDock <name>
//   open path <path>
//   open link <link>
//   previousApp
//   runShortcut <name>
//   position <seconds>        without needless decimals: 70, 70.5
//
// Reading (volume, isMuted, display, keyboard, hotKey, state(), shortcutNames()) is not logged.
// A call is logged whatever it returns. What a call returns is set through the property `<call>Works`.
// If it returns true, setting a value also changes what is read afterwards.

final class FakeLog {
    var lines: [String] = []
}

final class FakePorts {
    let keys: FakeKeys
    let audio: FakeAudio
    let brightness: FakeBrightness
    let system: FakeSystem
    let media: FakeMedia

    private let sharedLog = FakeLog()

    var log: [String] {
        get { sharedLog.lines }
        set { sharedLog.lines = newValue }
    }

    var ports: SystemPorts {
        SystemPorts(keys: keys, audio: audio, brightness: brightness, system: system, media: media)
    }

    init() {
        keys = FakeKeys(log: sharedLog)
        audio = FakeAudio(log: sharedLog)
        brightness = FakeBrightness(log: sharedLog)
        system = FakeSystem(log: sharedLog)
        media = FakeMedia(log: sharedLog)
    }
}

final class FakeKeys: KeyPosting {
    private let log: FakeLog
    init(log: FakeLog) { self.log = log }

    func press(_ stroke: KeyStroke) {
        log.lines.append("press \(stroke.modifiers.symbols)\(Self.name(of: stroke.key))")
    }

    func setModifierHeld(_ modifier: ModifierSet, _ held: Bool) {
        log.lines.append("\(held ? "hold" : "release") \(modifier.symbols)")
    }

    func mediaKey(_ key: MediaKey) { log.lines.append("media \(key)") }
    func scroll(dx: Int32, dy: Int32) { log.lines.append("scroll \(dx) \(dy)") }
    func type(_ text: String) { log.lines.append("type \(text)") }

    private static func name(of key: Key) -> String {
        switch key {
        case let .character(character): String(character)
        case let .code(code): "#\(code)"
        case .tab: "⇥"
        case .space: "space"
        case .escape: "⎋"
        case .left: "←"
        case .right: "→"
        case .up: "↑"
        case .down: "↓"
        case .f11: "F11"
        }
    }
}

final class FakeAudio: AudioControlling {
    var volume: Double? = 0.5
    var isMuted: Bool? = false
    var setVolumeWorks = true
    var setMutedWorks = true

    private let log: FakeLog
    init(log: FakeLog) { self.log = log }

    func setVolume(_ value: Double) -> Bool {
        log.lines.append("volume \(twoDecimals(value))")
        if setVolumeWorks { volume = value }
        return setVolumeWorks
    }

    func setMuted(_ muted: Bool) -> Bool {
        log.lines.append("mute \(muted)")
        if setMutedWorks { isMuted = muted }
        return setMutedWorks
    }
}

final class FakeBrightness: BrightnessControlling {
    var display: Double? = 0.5
    var keyboard: Double? = 0.5
    var setDisplayWorks = true
    var setKeyboardWorks = true

    private let log: FakeLog
    init(log: FakeLog) { self.log = log }

    func setDisplay(_ value: Double) -> Bool {
        log.lines.append("display \(twoDecimals(value))")
        if setDisplayWorks { display = value }
        return setDisplayWorks
    }

    func setKeyboard(_ value: Double) -> Bool {
        log.lines.append("keyboard \(twoDecimals(value))")
        if setKeyboardWorks { keyboard = value }
        return setKeyboardWorks
    }
}

final class FakeSystem: SystemCommanding {
    var sleepDisplayWorks = true
    var openMissionControlWorks = true
    var coreDockWorks = true
    var openPathWorks = true
    var openLinkWorks = true
    var activatePreviousAppWorks = true
    var runShortcutWorks = true
    /// By identifier. Starts with the defaults of macOS.
    var hotKeys: [Int: (stroke: KeyStroke, isEnabled: Bool)] = [
        64: (KeyStroke(.code(49), .command), true),
        79: (KeyStroke(.code(123), .control), true),
        81: (KeyStroke(.code(124), .control), true),
    ]
    var names = ["Morning", "Evening"]

    private let log: FakeLog
    init(log: FakeLog) { self.log = log }

    func sleepDisplay() -> Bool { record("sleepDisplay", sleepDisplayWorks) }
    func openMissionControl() -> Bool { record("missionControl", openMissionControlWorks) }
    func coreDock(_ notification: String) -> Bool { record("coreDock \(notification)", coreDockWorks) }
    func open(path: String) -> Bool { record("open path \(path)", openPathWorks) }
    func open(link: String) -> Bool { record("open link \(link)", openLinkWorks) }
    func activatePreviousApp() -> Bool { record("previousApp", activatePreviousAppWorks) }
    func runShortcut(_ name: String) -> Bool { record("runShortcut \(name)", runShortcutWorks) }

    func shortcutNames() -> [String] { names }

    /// An identifier without an entry counts as switched off.
    func hotKey(_ id: Int) -> (stroke: KeyStroke, isEnabled: Bool) {
        hotKeys[id] ?? (KeyStroke(.code(0)), false)
    }

    private func record(_ line: String, _ result: Bool) -> Bool {
        log.lines.append(line)
        return result
    }
}

final class FakeMedia: MediaScrubbing {
    /// `nil` stands for no running player.
    var current: (position: Double, duration: Double)? = (position: 50, duration: 200)
    var setPositionWorks = true

    private let log: FakeLog
    init(log: FakeLog) { self.log = log }

    func state() -> (position: Double, duration: Double)? { current }

    func setPosition(_ seconds: Double) -> Bool {
        log.lines.append("position \(String(format: "%g", seconds))")
        if setPositionWorks { current?.position = seconds }
        return setPositionWorks
    }
}

private func twoDecimals(_ value: Double) -> String {
    String(format: "%.2f", value)
}
