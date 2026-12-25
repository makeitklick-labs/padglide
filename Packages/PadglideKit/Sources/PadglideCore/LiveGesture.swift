import Foundation

/// What the picture of the trackpad shows while the user tries the gestures: the fingers, the held keys, the field
/// that is being slid on, and the last tap.
public struct LiveGesture: Equatable, Sendable {
    public struct Tap: Equatable, Sendable {
        public let field: UUID
        /// Counts up, so that two taps on the same field can be told apart.
        public let count: Int
    }

    public private(set) var input: InputState
    /// From the recognition of a slide or a tap to its end.
    public private(set) var slidingField: UUID?
    public private(set) var lastTap: Tap?

    /// `input` is what is known when the observation begins.
    public init(input: InputState = InputState()) {
        self.input = input
    }

    public mutating func note(_ activity: EngineActivity) {
        switch activity {
        case let .input(input): self.input.apply(input)
        case let .event(.began(id)): slidingField = id
        case .event(.ended), .event(.disarmed): slidingField = nil
        case let .event(.fire(id)): lastTap = Tap(field: id, count: (lastTap?.count ?? 0) + 1)
        case .event(.armed), .event(.slide): break
        }
    }
}
