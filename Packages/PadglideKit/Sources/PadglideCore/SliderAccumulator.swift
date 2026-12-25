import Foundation

public enum SliderOutput: Equatable, Sendable {
    /// Change as a fraction of the value range.
    case value(Double)
    /// Whole steps of a stepped slider.
    case steps(Int)
}

/// Turns the finger's travel on a slider field into what the slider puts out.
public struct SliderAccumulator: Sendable {
    private static let maxStepsPerCall = 5.0
    /// Keeps travel that adds up to a whole step from falling short by a rounding error.
    private static let roundingTolerance = 1e-9

    private let style: SliderStyle
    private let factor: Double
    private let stepDistance: Double
    /// Travel of a stepped slider that has not yet made up a whole step.
    private var remainder = 0.0

    public init(
        style: SliderStyle,
        sensitivity: Double,
        isInverted: Bool,
        stepDistance: Double = Thresholds.standard.stepDistance
    ) {
        self.style = style
        self.factor = isInverted ? -sensitivity : sensitivity
        self.stepDistance = stepDistance
    }

    /// `delta` is the finger's travel in trackpad units, positive meaning up or right.
    /// Returns nil when there is nothing to put out.
    public mutating func add(_ delta: Double) -> SliderOutput? {
        let travel = delta * factor
        switch style {
        case .continuous:
            return travel == 0 ? nil : .value(travel)
        case .stepped:
            remainder += travel
            let whole = (remainder / stepDistance + (remainder < 0 ? -1 : 1) * Self.roundingTolerance)
                .rounded(.towardZero)
            guard whole != 0 else { return nil }
            if abs(whole) > Self.maxStepsPerCall {
                remainder = 0
                return .steps(Int(whole < 0 ? -Self.maxStepsPerCall : Self.maxStepsPerCall))
            }
            remainder -= whole * stepDistance
            return .steps(Int(whole))
        }
    }
}
