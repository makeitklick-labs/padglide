import AppKit
import CMultitouch
import os
import PadglideCore

/// Reads the finger positions from all trackpads through Apple's private MultitouchSupport framework.
///
/// Starts over when the Mac wakes up and when a trackpad comes or goes. Once started, it keeps looking for
/// trackpads until `stop()`, even while there is none.
public final class MultitouchSource: TouchSource {
    public var onFrame: ((TouchFrame) -> Void)?
    public private(set) var aspectRatio = 1.625
    public var isRunning: Bool { !running.isEmpty }

    private let listTrackpads: () -> [any Trackpad]
    private let wakeCenter: NotificationCenter
    private let clock: () -> TimeInterval

    private var running: [any Trackpad] = []
    /// What was connected at the last start, including trackpads that could not be started.
    private var knownIDs: [UInt64] = []
    /// Counts starts and stops. Frames that were queued under an earlier number are dropped.
    private var generation = 0
    private var arbiter = TrackpadArbiter()
    private var wakeObserver: (any NSObjectProtocol)?
    private var checkTimer: (any DispatchSourceTimer)?

    public convenience init() {
        self.init(listTrackpads: MultitouchDevice.all)
    }

    init(
        listTrackpads: @escaping () -> [any Trackpad],
        wakeCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
    ) {
        self.listTrackpads = listTrackpads
        self.wakeCenter = wakeCenter
        self.clock = clock
        updateAspectRatio(from: listTrackpads())
    }

    deinit {
        endWatching()
        disconnect()
    }

    @discardableResult
    public func start() -> Bool {
        guard !isRunning else { return true }
        beginWatching()
        reconnect()
        return isRunning
    }

    public func stop() {
        endWatching()
        disconnect()
    }

    // MARK: Trackpads

    private func reconnect() {
        let wasRunning = isRunning
        disconnect()
        // Taken before the first trackpad starts, so that no real frame is older than the empty one.
        let time = clock()
        let trackpads = listTrackpads()
        knownIDs = trackpads.map(\.id).sorted()
        updateAspectRatio(from: trackpads)
        let generation = generation
        running = trackpads.enumerated().filter { index, trackpad in
            trackpad.start { [weak self, clock] contacts in
                // On a thread of the framework. The framework's own time stamps have an unknown origin.
                let frame = TouchMapping.frame(states: contacts, time: clock())
                DispatchQueue.main.async {
                    self?.receive(frame, from: index, generation: generation)
                }
            }
        }.map(\.element)
        // Also when the last trackpad is gone: its fingers will not lift any more.
        if wasRunning || isRunning {
            onFrame?(TouchFrame(time: time, touches: []))
        }
    }

    private func disconnect() {
        generation += 1
        arbiter = TrackpadArbiter()
        running.forEach { $0.stop() }
        running = []
    }

    private func receive(_ frame: TouchFrame, from trackpad: Int, generation: Int) {
        guard generation == self.generation, arbiter.accepts(frame, from: trackpad) else { return }
        onFrame?(frame)
    }

    private func updateAspectRatio(from trackpads: [any Trackpad]) {
        if let ratio = trackpads.first(where: \.isBuiltIn)?.aspectRatio { aspectRatio = ratio }
    }

    // MARK: Watching for changes

    private func beginWatching() {
        guard checkTimer == nil else { return }
        wakeObserver = wakeCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            guard let self, checkTimer != nil else { return }
            reconnect()
        }
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + 5, repeating: 5, leeway: .seconds(1))
        timer.setEventHandler { [weak self] in self?.checkTrackpads() }
        timer.resume()
        checkTimer = timer
    }

    private func endWatching() {
        checkTimer?.cancel()
        checkTimer = nil
        if let wakeObserver { wakeCenter.removeObserver(wakeObserver) }
        wakeObserver = nil
    }

    /// Starts over if a trackpad came or went, or if none could be started so far.
    func checkTrackpads() {
        guard !isRunning || listTrackpads().map(\.id).sorted() != knownIDs else { return }
        reconnect()
    }
}

enum TouchMapping {
    typealias Contact = (id: Int32, state: Int32, x: Float, y: Float)

    /// States 3 (touching down) and 4 (resting) count as a finger on the trackpad. The others are approaching
    /// or lifting, so the last reports of a contact already yield a frame without it.
    /// A contact whose position is not a finite number is left out, because nothing further on could deal with it.
    static func frame(states: [(id: Int32, state: Int32, x: Float, y: Float)], time: TimeInterval) -> TouchFrame {
        let touches = states
            .filter { ($0.state == 3 || $0.state == 4) && $0.x.isFinite && $0.y.isFinite }
            .map { Touch(id: $0.id, x: Double($0.x), y: Double($0.y)) }
        return TouchFrame(time: time, touches: touches)
    }
}

/// Lets only one trackpad through at a time, so that the fingers of two never mix.
private struct TrackpadArbiter {
    /// The trackpad with fingers on it that is being heard.
    private var active: Int?
    /// Trackpads with fingers that landed unheard. They stay out until those are lifted:
    /// let in halfway, a resting finger would look like one that has just landed.
    private var ignored: Set<Int> = []

    mutating func accepts(_ frame: TouchFrame, from trackpad: Int) -> Bool {
        if frame.touches.isEmpty {
            ignored.remove(trackpad)
            guard active == nil || active == trackpad else { return false }
            active = nil
            return true
        }
        if active == nil, !ignored.contains(trackpad) { active = trackpad }
        if active != trackpad { ignored.insert(trackpad) }
        return active == trackpad
    }
}

/// A connected trackpad.
protocol Trackpad: AnyObject {
    var id: UInt64 { get }
    var isBuiltIn: Bool { get }
    /// Width divided by height, `nil` if unknown.
    var aspectRatio: Double? { get }
    /// Returns whether it runs. The closure is called on any thread.
    func start(onContacts: @escaping ([TouchMapping.Contact]) -> Void) -> Bool
    func stop()
}

/// A device of the MultitouchSupport framework.
final class MultitouchDevice: Trackpad {
    /// The framework's callback carries no context, only the device. This leads from there to the closure.
    private static let handlers = OSAllocatedUnfairLock<[MTDeviceRef: ([TouchMapping.Contact]) -> Void]>(
        uncheckedState: [:]
    )

    private static let callback: MTContactCallbackFunction = { device, touches, count, _, _ in
        guard let device, let handler = handlers.withLockUnchecked({ $0[device] }) else { return 0 }
        handler(UnsafeBufferPointer(start: touches, count: touches == nil ? 0 : Int(count)).map { touch in
            let position = touch.normalized.position
            return (id: touch.pathIndex, state: touch.state, x: position.x, y: position.y)
        })
        return 0
    }

    static func all() -> [any Trackpad] {
        guard let list = MTDeviceCreateList()?.takeRetainedValue() as [AnyObject]? else { return [] }
        return list.map(MultitouchDevice.init)
    }

    /// Keeps the device alive; `ref` is the same object as the framework's functions want it.
    private let device: AnyObject
    private var ref: MTDeviceRef { Unmanaged.passUnretained(device).toOpaque() }

    private init(_ device: AnyObject) {
        self.device = device
    }

    var id: UInt64 {
        var id: UInt64 = 0
        _ = MTDeviceGetDeviceID(ref, &id)
        return id
    }

    var isBuiltIn: Bool { MTDeviceIsBuiltIn(ref) }

    var aspectRatio: Double? {
        var (width, height): (Int32, Int32) = (0, 0)
        guard MTDeviceGetSensorSurfaceDimensions(ref, &width, &height) == 0, width > 0, height > 0 else { return nil }
        return Double(width) / Double(height)
    }

    func start(onContacts: @escaping ([TouchMapping.Contact]) -> Void) -> Bool {
        let ref = ref
        Self.handlers.withLockUnchecked { $0[ref] = onContacts }
        MTRegisterContactFrameCallback(ref, Self.callback)
        guard MTDeviceStart(ref, 0) == 0 else {
            unregister()
            return false
        }
        return true
    }

    func stop() {
        unregister()
        _ = MTDeviceStop(ref)
    }

    private func unregister() {
        let ref = ref
        MTUnregisterContactFrameCallback(ref, Self.callback)
        Self.handlers.withLockUnchecked { $0[ref] = nil }
    }
}
