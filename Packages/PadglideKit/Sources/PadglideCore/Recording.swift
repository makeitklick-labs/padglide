import Foundation

/// A recorded trackpad session: everything the engine was given, in order.
public struct Recording: Codable, Sendable {
    public var aspectRatio: Double
    public var inputs: [EngineInput]

    public init(aspectRatio: Double, inputs: [EngineInput]) {
        self.aspectRatio = aspectRatio
        self.inputs = inputs
    }

    /// Runs the inputs through a new engine with the standard thresholds.
    public func replay(config: Config) -> [GestureEvent] {
        let engine = GestureEngine(config: config, thresholds: .standard, aspectRatio: aspectRatio)
        return inputs.flatMap(engine.handle)
    }
}

/// What the inputs so far say about the trackpad, the keys and the mouse button.
public struct InputState: Equatable, Sendable {
    public private(set) var modifiers: ModifierSet = []
    public private(set) var isButtonDown = false
    /// `nil` until a frame arrives. Trackpads send frames as long as a finger lies on them, so there is none then.
    public private(set) var frame: TouchFrame?

    public var touches: [Touch] { frame?.touches ?? [] }

    public init() {}

    /// The keys and the button of one state with the fingers of another.
    public init(keysOf state: InputState, frame: TouchFrame?) {
        self = state
        self.frame = frame
    }

    public mutating func apply(_ input: EngineInput) {
        switch input {
        case let .frame(frame): self.frame = frame
        case let .modifiers(modifiers): self.modifiers = modifiers
        case let .mouseButton(isDown): isButtonDown = isDown
        case .keyDown: break
        }
    }

    /// Leads a new engine to this state. A finger that is down is left out: its next frame shows it as one that
    /// was there before.
    var openingInputs: [EngineInput] {
        var inputs = [EngineInput.modifiers(modifiers)]
        if isButtonDown { inputs.append(.mouseButton(isDown: true)) }
        if touches.isEmpty { inputs.append(.frame(frame ?? TouchFrame(time: 0, touches: []))) }
        return inputs
    }
}

/// Builds a recording from the inputs it is given. Stops taking them at the time limit, so that a forgotten
/// recording cannot grow forever. All times come from the same clock, in seconds.
public struct InputRecorder: Sendable {
    public static let timeLimit: TimeInterval = 600

    public private(set) var recording: Recording
    private let start: TimeInterval
    private let timeLimit: TimeInterval

    public init(
        aspectRatio: Double, opening state: InputState, at time: TimeInterval,
        timeLimit: TimeInterval = InputRecorder.timeLimit
    ) {
        recording = Recording(aspectRatio: aspectRatio, inputs: state.openingInputs)
        start = time
        self.timeLimit = timeLimit
    }

    public mutating func add(_ input: EngineInput, at time: TimeInterval) {
        if !isOver(at: time) { recording.inputs.append(input) }
    }

    public func isOver(at time: TimeInterval) -> Bool { time - start >= timeLimit }

    public func elapsed(at time: TimeInterval) -> TimeInterval { min(time - start, timeLimit) }
}

/// Writes recordings as JSON, each into a file of its own.
public struct RecordingStore: Sendable {
    private let directory: URL
    private let timeZone: TimeZone

    public init(directory: URL, timeZone: TimeZone = .current) {
        self.directory = directory
        self.timeZone = timeZone
    }

    /// Returns the new file, named after the start of the recording: `2026-12-25_18-30-00.json`.
    public func save(_ recording: Recording, startedAt date: Date) throws -> URL {
        let data = try JSONEncoder().encode(recording)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = unusedFile(for: date)
        try data.write(to: file, options: .atomic)
        return file
    }

    private func unusedFile(for date: Date) -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let stem = formatter.string(from: date)
        var file = directory.appending(path: "\(stem).json", directoryHint: .notDirectory)
        var attempt = 1
        while FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) {
            attempt += 1
            file = directory.appending(path: "\(stem)-\(attempt).json", directoryHint: .notDirectory)
        }
        return file
    }
}
