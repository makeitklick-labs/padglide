import AppKit
import Observation
import os
import PadglideActions
import PadglideCore
import PadglideInput
import ServiceManagement

/// The running app: the configuration, the permission, and everything that turns fingers into actions.
@MainActor @Observable
final class AppModel {
    /// Every change applies at once and is saved a moment later. Before `start()` it is only a value.
    var config = Config.standard {
        didSet {
            guard isStarted, config != oldValue else { return }
            session?.config = config
            saver.save(config)
        }
    }

    private(set) var isAccessibilityGranted: Bool
    /// The modifier keys are being heard. `false` as well while the Mac is locked or another user is active.
    private(set) var isListening: Bool
    /// A trackpad is there, and its driver has agreed to deliver finger positions.
    private(set) var isReadingTrackpad: Bool
    /// There was no configuration file yet.
    private(set) var isFirstStart = false

    /// The configuration file could not be used. It was set aside, and the standard setup was loaded.
    private(set) var wasConfigRecovered = false
    /// How much of the last loaded or imported configuration was left out because it could not be used.
    private(set) var removedFields = 0
    private(set) var removedLayers = 0
    /// The last attempt to save the configuration failed.
    private(set) var couldNotSave = false

    /// Set while a file dialog or the recording of a shortcut runs, so that the popover does not close meanwhile.
    var keepsPopoverOpen = false

    private static let log = Logger(subsystem: AppInfo.bundleID, category: "app")

    @ObservationIgnored private let store: ConfigStore
    @ObservationIgnored private let saver: ConfigSaver
    @ObservationIgnored private var isStarted = false
    /// What runs from the start to the end of the app.
    @ObservationIgnored private var system: (source: MultitouchSource, runner: ActionRunner, haptics: PersistentHaptics)?
    /// Created once, because from then on it remembers which apps were active.
    @ObservationIgnored private lazy var ports = SystemPorts.live()
    /// What needs the permission. Built anew with every grant, because event taps do not survive its withdrawal.
    @ObservationIgnored private var session: GestureSession?
    /// `nil` until the trackpad sends one. A new session has to know whether a finger is down already.
    @ObservationIgnored private var lastFrame: TouchFrame?
    @ObservationIgnored private lazy var hud = HUDController()
    @ObservationIgnored private var permissionTimer: Timer?
    @ObservationIgnored private var inspector: TouchInspector?
    @ObservationIgnored private var settings: SettingsWindow?
    @ObservationIgnored private var welcome: WelcomeWindow?
    /// Whoever wants to hear of everything the engine gets and recognises, and of what the actions report.
    /// Without the permission there is no engine, only frames.
    @ObservationIgnored private var observers: [UUID: Observer] = [:] {
        didSet { session?.onActivity = activityHandler }
    }

    private struct Observer {
        let activity: (EngineActivity) -> Void
        let feedback: (ActionFeedback) -> Void
    }

    convenience init() {
        self.init(
            isAccessibilityGranted: Permissions.isAccessibilityGranted, isListening: false, isReadingTrackpad: false
        )
    }

    /// The preview renderer decides itself about what the interface shows. As long as nobody calls `start()`, the
    /// model neither listens nor touches the support folder.
    init(isAccessibilityGranted: Bool, isListening: Bool = true, isReadingTrackpad: Bool = true) {
        self.isAccessibilityGranted = isAccessibilityGranted
        self.isListening = isListening
        self.isReadingTrackpad = isReadingTrackpad
        store = ConfigStore(directory: AppInfo.supportDirectory)
        saver = ConfigSaver(store: store)
        saver.onResult = { [weak self] in self?.noteSaving($0) }
    }

    // MARK: Start and stop

    /// Loads the configuration and starts listening. Called once, when the app has launched.
    func start() {
        guard !isStarted else { return }
        loadConfig()
        isStarted = true

        let source = MultitouchSource()
        source.onFrame = { [weak self] in self?.receive($0) }
        source.start()
        system = (source, ActionRunner(ports: ports), PersistentHaptics())

        observeSession()
        checkState()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkState() }
        }
        // Lets macOS wake the Mac for several timers at once.
        timer.tolerance = 0.3
        RunLoop.main.add(timer, forMode: .common)
        permissionTimer = timer
    }

    /// Lets go of the pointer and of held keys. Called when the app quits.
    func stop() {
        permissionTimer?.invalidate()
        permissionTimer = nil
        endGestures()
        inspector?.state.finishRecording()
        system?.source.stop()
        system = nil
        saver.flush()
    }

    private func receive(_ frame: TouchFrame) {
        lastFrame = frame
        if let session { session.handle(.frame(frame)) } else { activityHandler?(.input(.frame(frame))) }
    }

    /// What can change at any time without a notice: the permission and the trackpad.
    private func checkState() {
        checkPermission()
        let isReading = system?.source.isRunning == true
        if isReading != isReadingTrackpad { isReadingTrackpad = isReading }
    }

    private func checkPermission() {
        let isGranted = Permissions.isAccessibilityGranted
        if isGranted != isAccessibilityGranted { isAccessibilityGranted = isGranted }
        if !isGranted {
            endGestures()
        } else if session == nil {
            beginGestures()
        }
    }

    /// If listening fails, the next check of the permission tries again.
    private func beginGestures() {
        guard let system else { return }
        // `GestureSession` could check with the system whether the modifiers are really held (`systemModifiers`).
        // That is off, because it would reject real gestures: the app's own key presses change both tables of
        // `CGEventSource.flagsState`, and after an artificial ⌘-up the system no longer shows a ⌘ that is held.
        // Before switching it on, measure what the tables show while a real ⌘ is held, after the app's own
        // shortcuts, after media keys and after "Switch Apps".
        let session = GestureSession(
            config: config,
            aspectRatio: system.source.aspectRatio,
            runner: system.runner,
            suppressor: EventSuppressor(),
            haptics: system.haptics,
            monitor: ModifierMonitor(),
            lastFrame: lastFrame
        )
        session.onFeedback = { [weak self] feedback in
            guard let self else { return }
            hud.show(feedback)
            observers.values.forEach { $0.feedback(feedback) }
        }
        session.onActivity = activityHandler
        guard session.start() else { return }
        self.session = session
        noteListening(true)
    }

    private func endGestures() {
        session?.stop()
        session = nil
        noteListening(false)
    }

    private func noteListening(_ isListening: Bool) {
        if self.isListening != isListening { self.isListening = isListening }
    }

    var gestureStatus: GestureStatus {
        GestureStatus(
            isEnabled: config.isEnabled, isAccessibilityGranted: isAccessibilityGranted, isListening: isListening,
            isReadingTrackpad: isReadingTrackpad
        )
    }

    // MARK: Sleep, lock screen and other users

    private func observeSession() {
        let workspace = NSWorkspace.shared.notificationCenter
        // macOS documents no notification for the lock screen, but has sent these for many years.
        let distributed = DistributedNotificationCenter.default()
        let away: [(NotificationCenter, Notification.Name)] = [
            (workspace, NSWorkspace.willSleepNotification),
            (workspace, NSWorkspace.sessionDidResignActiveNotification),
            (distributed, Notification.Name("com.apple.screenIsLocked")),
        ]
        let back: [(NotificationCenter, Notification.Name)] = [
            (workspace, NSWorkspace.didWakeNotification),
            (workspace, NSWorkspace.sessionDidBecomeActiveNotification),
            (distributed, Notification.Name("com.apple.screenIsUnlocked")),
        ]
        // The observers stay for as long as the app runs, so nobody keeps the tokens.
        for (center, name) in away {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.pauseSession() }
            }
        }
        for (center, name) in back {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.restartSession() }
            }
        }
    }

    private func pauseSession() {
        session?.stop()
        noteListening(false)
    }

    private func restartSession() {
        guard let session else { return }
        if session.start() { noteListening(true) } else { endGestures() }
    }

    // MARK: Configuration

    func resetToStandard() {
        config = .standard
        clearConfigNotice()
        // Also without a change: the file may still hold what the notice was about.
        saver.save(config)
        saver.flush()
    }

    func exportConfig(to url: URL) throws {
        saver.flush()
        try store.export(config, to: url)
    }

    /// Takes the layers and the width of the edges. Throws if the file cannot be used; then nothing changes.
    func importConfig(from url: URL) throws {
        let imported = try store.importConfig(from: url)
        saver.flush()
        config = cleaned(config.takingLayout(of: imported))
        wasConfigRecovered = false
        // Also without a change, as with the reset.
        saver.save(config)
    }

    /// Writes the cleaned configuration, so that the next start does not report the same again.
    func dismissConfigNotice() {
        clearConfigNotice()
        saver.save(config)
    }

    func dismissSaveNotice() {
        couldNotSave = false
    }

    private func clearConfigNotice() {
        wasConfigRecovered = false
        removedFields = 0
        removedLayers = 0
    }

    private func loadConfig() {
        isFirstStart = !hasConfigFile
        let (loaded, wasRecovered) = store.load()
        config = cleaned(loaded)
        wasConfigRecovered = wasRecovered
        // After the first start and after a recovery. A file from which something was left out stays as it is
        // until the next change.
        if !hasConfigFile {
            saver.save(config)
            saver.flush()
        }
    }

    private var hasConfigFile: Bool {
        FileManager.default.fileExists(atPath: store.fileURL.path(percentEncoded: false))
    }

    private func cleaned(_ config: Config) -> Config {
        let result = config.sanitized()
        removedFields = result.removedFields
        removedLayers = result.removedLayers
        return result.config
    }

    private func noteSaving(_ error: Error?) {
        couldNotSave = error != nil
        if let error { Self.log.error("Saving the configuration failed: \(error)") }
    }

    // MARK: What the interface asks of the system

    /// The actions that this Mac can carry out.
    var availableActions: [ActionDescriptor] {
        ActionCatalog.all.filter { ActionCatalog.isAvailable($0.id, ports: ports) }
    }

    /// Waits for a command line tool, away from the main thread.
    func shortcutNames() async -> [String] {
        // This one function may be called from any thread: it only starts the tool and reads what it prints.
        nonisolated(unsafe) let system = ports.system
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async { continuation.resume(returning: system.shortcutNames()) }
        }
    }

    /// Lets the trackpad confirm a change, if the user wants haptics.
    func tick() {
        if config.hapticsEnabled { system?.haptics.tick() }
    }

    // MARK: Observers

    /// `nil` while nobody listens, so that the session does not report into the void a hundred times a second.
    private var activityHandler: ((EngineActivity) -> Void)? {
        guard !observers.isEmpty else { return nil }
        return { [weak self] activity in self?.observers.values.forEach { $0.activity(activity) } }
    }

    /// Returns what `stopObserving` takes.
    func observe(
        activity: @escaping (EngineActivity) -> Void, feedback: @escaping (ActionFeedback) -> Void = { _ in }
    ) -> UUID {
        let id = UUID()
        observers[id] = Observer(activity: activity, feedback: feedback)
        return id
    }

    func stopObserving(_ id: UUID) {
        observers[id] = nil
    }

    // MARK: Windows

    /// Opens the window that shows the fingers, or brings it to the front.
    func openTouchInspector() {
        if let inspector, inspector.isOpen { return inspector.show() }
        let inspector = TouchInspector(model: self)
        let observation = observe { [weak inspector] in inspector?.state.note($0) }
        // The closed window stays until the next one replaces it, because it must not go away while it closes.
        inspector.onClose = { [weak self] in self?.stopObserving(observation) }
        self.inspector = inspector
        inspector.show()
    }

    func openSettings(_ pane: SettingsPane = .general) {
        let settings = settings ?? SettingsWindow(model: self)
        self.settings = settings
        settings.show(pane)
    }

    /// The three steps for the first start. They can be seen again at any time.
    func openWelcome() {
        let welcome = welcome ?? WelcomeWindow(model: self)
        self.welcome = welcome
        welcome.show()
    }

    /// The last known state of the keys and the button. Without the permission nothing is known.
    var inputState: InputState { session?.inputState ?? InputState() }

    /// Width of the trackpad divided by its height. Before `start()` a usual value.
    var trackpadAspectRatio: Double { system?.source.aspectRatio ?? 1.6 }

    // MARK: Login item

    /// The last attempt to change the login item did not lead to what the user wanted.
    private(set) var couldNotChangeLoginItem = false

    /// Read from the system, because the user can change it in System Settings as well.
    var launchAtLogin: Bool {
        get {
            access(keyPath: \.launchAtLogin)
            return SMAppService.mainApp.status == .enabled
        }
        set {
            withMutation(keyPath: \.launchAtLogin) {
                do {
                    if newValue {
                        try SMAppService.mainApp.register()
                    } else {
                        try SMAppService.mainApp.unregister()
                    }
                } catch {
                    Self.log.error("Changing the login item failed: \(error)")
                }
            }
            // Without an error, macOS may still wait for the user's approval in System Settings.
            couldNotChangeLoginItem = launchAtLogin != newValue
        }
    }

    /// Reads the state again.
    func refreshLoginItem() {
        withMutation(keyPath: \.launchAtLogin) {}
        couldNotChangeLoginItem = false
    }
}
