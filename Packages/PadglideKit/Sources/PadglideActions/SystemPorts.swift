import PadglideCore

/// A key, named by what it does rather than by where it is on the keyboard.
public enum Key: Hashable, Sendable {
    /// The key that types this character, lowercase.
    case character(Character)
    /// A key code, independent of the keyboard layout.
    case code(UInt16)
    case tab, space, escape, left, right, up, down, f11
}

/// A key together with the modifier keys that go with it.
public struct KeyStroke: Hashable, Sendable {
    public var key: Key
    public var modifiers: ModifierSet

    public init(_ key: Key, _ modifiers: ModifierSet = []) {
        self.key = key
        self.modifiers = modifiers
    }
}

public enum MediaKey: Sendable {
    case playPause, next, previous
}

/// Posts artificial events. They carry the modifier keys given here and not the ones that are held.
public protocol KeyPosting: AnyObject {
    func press(_ stroke: KeyStroke)
    /// Holds modifier keys down across several key presses, as the app switcher needs it.
    func setModifierHeld(_ modifier: ModifierSet, _ held: Bool)
    func mediaKey(_ key: MediaKey)
    /// Pixels. A positive `dy` scrolls up, a positive `dx` to the left.
    func scroll(dx: Int32, dy: Int32)
    func type(_ text: String)
}

/// The default output device. Values go from 0 to 1.
public protocol AudioControlling: AnyObject {
    /// `nil` if the device has no volume control.
    var volume: Double? { get }
    func setVolume(_ value: Double) -> Bool
    /// `nil` if the device cannot be muted.
    var isMuted: Bool? { get }
    func setMuted(_ muted: Bool) -> Bool
}

/// Values go from 0 to 1.
public protocol BrightnessControlling: AnyObject {
    /// `nil` without a built-in display.
    var display: Double? { get }
    func setDisplay(_ value: Double) -> Bool
    /// `nil` without a keyboard backlight.
    var keyboard: Double? { get }
    func setKeyboard(_ value: Double) -> Bool
}

/// The functions that return `Bool` tell whether the command could be given, not whether it had an effect.
public protocol SystemCommanding: AnyObject {
    func sleepDisplay() -> Bool
    func openMissionControl() -> Bool
    /// Sends one of the notifications that the Dock listens to, such as `com.apple.showdesktop.awake`.
    func coreDock(_ notification: String) -> Bool
    /// `false` if there is nothing at the path.
    func open(path: String) -> Bool
    /// `false` if the text is not a URL with a scheme.
    func open(link: String) -> Bool
    /// `false` if no other app was active before.
    func activatePreviousApp() -> Bool
    /// A keyboard shortcut from System Settings: 64 Spotlight, 79 and 81 one desktop to the left and right.
    func hotKey(_ id: Int) -> (stroke: KeyStroke, isEnabled: Bool)
    /// Names from the Shortcuts app. Waits for a command line tool.
    func shortcutNames() -> [String]
    /// Returns at once; the shortcut runs on by itself.
    func runShortcut(_ name: String) -> Bool
}

/// The track in Music or Spotify, in seconds.
public protocol MediaScrubbing: AnyObject {
    /// `nil` if no player is running, none has a track, or the app may not control it.
    func state() -> (position: Double, duration: Double)?
    func setPosition(_ seconds: Double) -> Bool
}

/// Everything through which the actions reach the system. Used on the main thread.
public struct SystemPorts {
    public var keys: KeyPosting
    public var audio: AudioControlling
    public var brightness: BrightnessControlling
    public var system: SystemCommanding
    public var media: MediaScrubbing

    /// The real system. Create it once, when the app starts: from then on it remembers which apps were active.
    public static func live() -> SystemPorts {
        SystemPorts(
            keys: KeyPoster(),
            audio: AudioControl(),
            brightness: BrightnessControl(),
            system: SystemCommands(),
            media: MediaScrubber()
        )
    }
}
