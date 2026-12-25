import Foundation

/// What an observer hears of the recognition, in the order of the engine: each input, then the events it led to.
public enum EngineActivity: Equatable, Sendable {
    case input(EngineInput)
    case event(GestureEvent)
}

/// What the touch inspector shows: the current state of the inputs and of the recognition, and the last events.
public struct GestureLog: Sendable {
    public enum Phase: Equatable, Sendable {
        case idle, armed
        /// From the recognition of a tap or a slide to its end.
        case running
    }

    public struct Entry: Equatable, Identifiable, Sendable {
        /// Counts up.
        public let id: Int
        public let date: Date
        /// A run of slides in the same field is one entry, with the first of them.
        public let event: GestureEvent
    }

    private static let capacity = 10

    public private(set) var input: InputState
    public private(set) var phase = Phase.idle
    /// The newest comes first.
    public private(set) var entries: [Entry] = []

    /// `input` is what is known when the observation begins.
    public init(input: InputState = InputState()) {
        self.input = input
    }

    public mutating func note(_ activity: EngineActivity, at date: Date) {
        switch activity {
        case let .input(input): self.input.apply(input)
        case let .event(event): note(event, at: date)
        }
    }

    private mutating func note(_ event: GestureEvent, at date: Date) {
        switch event {
        case .armed: phase = .armed
        case .began: phase = .running
        case .disarmed, .ended: phase = .idle
        case .slide, .fire: break
        }
        if case let .slide(id, _) = event, case .slide(id, _) = entries.first?.event { return }
        entries.insert(Entry(id: (entries.first?.id ?? 0) + 1, date: date, event: event), at: 0)
        if entries.count > Self.capacity { entries.removeLast() }
    }
}
