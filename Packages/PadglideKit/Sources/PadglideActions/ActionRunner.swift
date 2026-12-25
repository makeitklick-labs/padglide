import Foundation
import PadglideCore

/// What to show the user after an action.
public enum ActionFeedback: Equatable, Sendable {
    case level(symbol: String, value: Double)
    case label(symbol: String, titleKey: String)
    case unavailable(symbol: String, reasonKey: String)
    case none
}

/// Carries out the actions of the catalog through the system ports. Used on the main thread.
public final class ActionRunner {
    /// A whole length of the trackpad.
    private static let scrollPixels = 2000.0
    /// Players take each new position through AppleScript, which is slow.
    private static let positionInterval: TimeInterval = 0.1
    /// The speakers do not follow a volume that is written with every frame of the trackpad: heard on a MacBook,
    /// 120 writes a second make the sound jump, 30 a second let it glide. With frames 8 ms apart, this lets
    /// every fourth one through.
    private static let volumeInterval: TimeInterval = 0.03
    /// Keeps sums of fractions from falling short by a rounding error.
    private static let roundingTolerance = 1e-6

    /// What has to be remembered from the beginning of a slide to its end.
    private struct Slide {
        let action: ActionRef
        /// The volume or brightness last set. Reading it back could lose small changes on a device with coarse steps.
        var level: Double?
        /// A volume that is wanted but not written yet, because the last one was written a moment ago.
        var heldBackVolume: Double?
        /// The sound may be muted. Asked only once per movement upwards, because asking takes time.
        var mayBeMuted = true
        /// Travel that has not yet made up a whole pixel.
        var scrollRemainder = 0.0
        var holdsCommand = false
        /// The wanted position in the track; `nil` without a player.
        var track: (position: Double, duration: Double)?
        var isPositionHeldBack = false
    }

    private let ports: SystemPorts
    private let clock: () -> TimeInterval
    private var openSlide: Slide?
    private var lastPositionTime = -TimeInterval.infinity
    private var lastVolumeTime = -TimeInterval.infinity

    public convenience init(ports: SystemPorts) {
        self.init(ports: ports, clock: { ProcessInfo.processInfo.systemUptime })
    }

    init(ports: SystemPorts, clock: @escaping () -> TimeInterval) {
        self.ports = ports
        self.clock = clock
    }

    /// Carries out a key action. Does nothing for a slider.
    public func perform(_ action: ActionRef) -> ActionFeedback {
        guard let descriptor = ActionCatalog.descriptor(action.id) else {
            return Self.unknownAction
        }
        guard descriptor.kind == .key else { return .none }
        let failure = ActionCatalog.parameterMatches(action) ? execute(action) : .invalidSetting
        if let failure {
            return unavailable(descriptor, failure)
        }
        return .label(symbol: descriptor.symbol, titleKey: descriptor.titleKey)
    }

    /// Starts a slide. One that is still open ends first.
    public func beginSlide(_ action: ActionRef) {
        finishSlide()
        openSlide = Slide(action: action)
        if action.id.rawValue == "trackPosition" {
            openSlide?.track = ports.media.state()
        }
    }

    /// Puts one output into the slide. A positive output means forward: up or to the right.
    public func slide(_ action: ActionRef, _ output: SliderOutput, horizontal: Bool) -> ActionFeedback {
        didHitLimit = false
        guard let descriptor = ActionCatalog.descriptor(action.id) else { return Self.unknownAction }
        switch (descriptor.kind, output) {
        case (.slider(.continuous), .value), (.slider(.stepped), .steps): break
        default: return .none
        }
        guard ActionCatalog.parameterMatches(action) else { return unavailable(descriptor, .invalidSetting) }
        if openSlide?.action != action { beginSlide(action) }

        switch output {
        case let .value(change): return move(descriptor, by: change, horizontal: horizontal)
        case let .steps(count): return count == 0 ? .none : step(descriptor, action.parameter, count)
        }
    }

    public func endSlide(_ action: ActionRef) {
        guard openSlide?.action == action else { return }
        finishSlide()
    }

    /// Writes what a slide has held back, once there is time for it. Asked for with every frame of the trackpad,
    /// so that a finger that stops does not leave the volume a step behind.
    public func catchUp() {
        guard let volume = openSlide?.heldBackVolume,
              clock() - lastVolumeTime >= Self.volumeInterval - Self.roundingTolerance else { return }
        _ = writeVolume(volume)
    }

    /// Whether the last `slide` ran into an end of its range.
    public private(set) var didHitLimit = false

    private func finishSlide() {
        guard let slide = openSlide else { return }
        openSlide = nil
        if let volume = slide.heldBackVolume {
            _ = writeVolume(volume)
        }
        if slide.holdsCommand {
            ports.keys.setModifierHeld(.command, false)
        }
        if slide.isPositionHeldBack, let track = slide.track {
            lastPositionTime = clock()
            _ = ports.media.setPosition(track.position)
        }
    }

    // MARK: Continuous sliders

    private func move(_ descriptor: ActionDescriptor, by change: Double, horizontal: Bool) -> ActionFeedback {
        switch descriptor.id.rawValue {
        case "volume":
            let feedback = moveLevel(
                descriptor, by: change, reason: .noVolumeControl,
                read: { ports.audio.volume }, write: paceVolume
            )
            if case .level = feedback { unmute(ifRaisedBy: change) }
            return feedback
        case "brightness":
            return moveLevel(
                descriptor, by: change, reason: .noBuiltInDisplay,
                read: { ports.brightness.display }, write: ports.brightness.setDisplay
            )
        case "keyboardBrightness":
            return moveLevel(
                descriptor, by: change, reason: .keyboardBacklight,
                read: { ports.brightness.keyboard }, write: ports.brightness.setKeyboard
            )
        case "scroll":
            scroll(by: change, horizontal: horizontal)
            return .none
        case "trackPosition":
            return moveInTrack(descriptor, by: change)
        default:
            return unavailable(descriptor, .invalidSetting)
        }
    }

    private func moveLevel(
        _ descriptor: ActionDescriptor,
        by change: Double,
        reason: UnavailableReason,
        read: () -> Double?,
        write: (Double) -> Bool
    ) -> ActionFeedback {
        guard let old = openSlide?.level ?? read() else { return unavailable(descriptor, reason) }
        let new = min(max(old + change, 0), 1)
        guard write(new) else { return unavailable(descriptor, reason) }
        openSlide?.level = new
        didHitLimit = new <= 0 || new >= 1
        return .level(symbol: descriptor.symbol, value: new)
    }

    /// Writes the volume if the last one was not written a moment ago, and holds it back otherwise.
    /// Holding back counts as done: whether the device takes a volume shows on the first one of a slide.
    private func paceVolume(_ volume: Double) -> Bool {
        guard clock() - lastVolumeTime >= Self.volumeInterval - Self.roundingTolerance else {
            openSlide?.heldBackVolume = volume
            return true
        }
        return writeVolume(volume)
    }

    private func writeVolume(_ volume: Double) -> Bool {
        lastVolumeTime = clock()
        openSlide?.heldBackVolume = nil
        return ports.audio.setVolume(volume)
    }

    /// Raising the volume brings the sound back, as the volume keys of the keyboard do. Lowering it does not.
    private func unmute(ifRaisedBy change: Double) {
        guard change > 0 else {
            openSlide?.mayBeMuted = true
            return
        }
        guard openSlide?.mayBeMuted == true else { return }
        openSlide?.mayBeMuted = false
        if ports.audio.isMuted == true { _ = ports.audio.setMuted(false) }
    }

    private func scroll(by change: Double, horizontal: Bool) {
        let travel = (openSlide?.scrollRemainder ?? 0) + change * Self.scrollPixels
        let pixels = (travel + (travel < 0 ? -1 : 1) * Self.roundingTolerance).rounded(.towardZero)
        openSlide?.scrollRemainder = travel - pixels
        guard pixels != 0 else { return }
        // A positive `dx` scrolls to the left, but moving the finger to the right means right.
        ports.keys.scroll(dx: horizontal ? Int32(-pixels) : 0, dy: horizontal ? 0 : Int32(pixels))
    }

    private func moveInTrack(_ descriptor: ActionDescriptor, by change: Double) -> ActionFeedback {
        guard var track = openSlide?.track else { return unavailable(descriptor, .noPlayer) }
        track.position = min(max(track.position + change * track.duration, 0), track.duration)
        openSlide?.track = track

        let now = clock()
        if now - lastPositionTime >= Self.positionInterval - Self.roundingTolerance {
            lastPositionTime = now
            openSlide?.isPositionHeldBack = false
            guard ports.media.setPosition(track.position) else {
                openSlide?.track = nil
                return unavailable(descriptor, .noPlayer)
            }
        } else {
            openSlide?.isPositionHeldBack = true
        }
        didHitLimit = track.position <= 0 || track.position >= track.duration
        return .level(symbol: descriptor.symbol, value: track.position / track.duration)
    }

    // MARK: Stepped sliders

    private func step(_ descriptor: ActionDescriptor, _ parameter: ActionParameter, _ count: Int) -> ActionFeedback {
        let isForward = count > 0
        let times = abs(count)
        let stroke: KeyStroke

        switch descriptor.id.rawValue {
        case "zoom":
            stroke = KeyStroke(.character(isForward ? "+" : "-"), .command)
        case "switchTabs":
            stroke = KeyStroke(.tab, isForward ? .control : [.control, .shift])
        case "switchDesktops":
            let hotKey = ports.system.hotKey(isForward ? 81 : 79)
            guard hotKey.isEnabled else { return unavailable(descriptor, .shortcutDisabled) }
            stroke = hotKey.stroke
        case "undoRedo":
            stroke = KeyStroke(.character("z"), isForward ? [.shift, .command] : .command)
        case "switchApps":
            // The switcher stays open for as long as ⌘ is held.
            if openSlide?.holdsCommand == false {
                ports.keys.setModifierHeld(.command, true)
                openSlide?.holdsCommand = true
            }
            press(KeyStroke(.tab, isForward ? .command : [.command, .shift]), times: times)
            return .none
        case "customPair":
            guard case let .pair(forward, backward) = parameter else {
                return unavailable(descriptor, .invalidSetting)
            }
            return perform(isForward ? forward : backward, times: times)
        default:
            return unavailable(descriptor, .invalidSetting)
        }

        press(stroke, times: times)
        return .label(symbol: descriptor.symbol, titleKey: descriptor.titleKey)
    }

    private func press(_ stroke: KeyStroke, times: Int) {
        for _ in 0..<times {
            ports.keys.press(stroke)
        }
    }

    /// Carries out a key action several times, but not again once it could not work.
    private func perform(_ action: ActionRef, times: Int) -> ActionFeedback {
        var feedback = ActionFeedback.none
        for _ in 0..<times {
            feedback = perform(action)
            if case .unavailable = feedback { break }
        }
        return feedback
    }

    // MARK: Unavailable

    private static let unknownAction = ActionFeedback.unavailable(
        symbol: "questionmark", reasonKey: UnavailableReason.invalidSetting.key
    )

    private func unavailable(_ descriptor: ActionDescriptor, _ reason: UnavailableReason) -> ActionFeedback {
        .unavailable(symbol: descriptor.symbol, reasonKey: reason.key)
    }

    // MARK: Key actions

    /// Returns why the action could not be carried out, or `nil` if it was.
    private func execute(_ action: ActionRef) -> UnavailableReason? {
        switch action.id.rawValue {
        case "playPause": return media(.playPause)
        case "nextTrack": return media(.next)
        case "previousTrack": return media(.previous)
        case "mute": return toggleMute()

        case "displaySleep": return check(ports.system.sleepDisplay(), otherwise: .commandFailed)
        case "lockScreen": return press(.character("q"), [.control, .command])
        case "screenshot":
            guard case let .screenshot(mode) = action.parameter else { return .invalidSetting }
            return screenshot(mode)

        case "missionControl": return check(ports.system.openMissionControl(), otherwise: .commandFailed)
        case "appWindows": return check(ports.system.coreDock("com.apple.expose.front.awake"), otherwise: .commandFailed)
        case "showDesktop": return check(ports.system.coreDock("com.apple.showdesktop.awake"), otherwise: .commandFailed)
        case "spotlight": return systemShortcut(64)

        case "copy": return press(.character("c"), .command)
        case "paste": return press(.character("v"), .command)
        case "cut": return press(.character("x"), .command)
        case "undo": return press(.character("z"), .command)
        case "redo": return press(.character("z"), [.shift, .command])
        case "selectAll": return press(.character("a"), .command)

        case "newTab": return press(.character("t"), .command)
        case "closeTab": return press(.character("w"), .command)
        case "nextTab": return press(.tab, .control)
        case "back": return press(.character("["), .command)
        case "forward": return press(.character("]"), .command)
        case "reload": return press(.character("r"), .command)
        case "minimize": return press(.character("m"), .command)
        case "fullscreen": return press(.character("f"), [.control, .command])
        case "lastApp": return check(ports.system.activatePreviousApp())

        case "openApp", "openFile", "openFolder":
            guard case let .path(path) = action.parameter else { return .invalidSetting }
            return check(ports.system.open(path: path))
        case "openLink":
            guard case let .link(link) = action.parameter else { return .invalidSetting }
            return check(ports.system.open(link: link), otherwise: .invalidSetting)

        case "customShortcut":
            guard case let .keyCombo(combo) = action.parameter else { return .invalidSetting }
            return press(.code(combo.keyCode), combo.modifiers)
        case "typeText":
            guard case let .text(text) = action.parameter else { return .invalidSetting }
            ports.keys.type(text)
            return nil
        case "runShortcut":
            guard case let .shortcutName(name) = action.parameter else { return .invalidSetting }
            return check(ports.system.runShortcut(name))

        default: return .invalidSetting
        }
    }

    private func check(_ worked: Bool, otherwise reason: UnavailableReason = .targetMissing) -> UnavailableReason? {
        worked ? nil : reason
    }

    private func press(_ key: Key, _ modifiers: ModifierSet) -> UnavailableReason? {
        ports.keys.press(KeyStroke(key, modifiers))
        return nil
    }

    private func media(_ key: MediaKey) -> UnavailableReason? {
        ports.keys.mediaKey(key)
        return nil
    }

    private func toggleMute() -> UnavailableReason? {
        guard let isMuted = ports.audio.isMuted else { return .noVolumeControl }
        return check(ports.audio.setMuted(!isMuted), otherwise: .noVolumeControl)
    }

    private func screenshot(_ mode: ScreenshotMode) -> UnavailableReason? {
        let digit: Character = switch mode {
        case .fullScreen: "3"
        case .selection: "4"
        case .toolbar: "5"
        }
        return press(.character(digit), [.shift, .command])
    }

    /// Presses a shortcut as it is set in System Settings, unless it is switched off there.
    private func systemShortcut(_ id: Int) -> UnavailableReason? {
        let (stroke, isEnabled) = ports.system.hotKey(id)
        guard isEnabled else { return .shortcutDisabled }
        ports.keys.press(stroke)
        return nil
    }
}
