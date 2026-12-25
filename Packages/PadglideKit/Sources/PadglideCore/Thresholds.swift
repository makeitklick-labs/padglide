import Foundation

/// The tuning constants of gesture recognition. Distances are fractions of the trackpad.
public struct Thresholds: Sendable {
    /// A tap lifts off sooner than this and moves less than `tapMaxTravel`.
    public var tapMaxDuration: TimeInterval
    public var tapMaxTravel: Double
    /// Movement along the edge from which on a slide is recognised.
    public var slideMinTravel: Double
    /// Travel per step of a stepped slider.
    public var stepDistance: Double
    public var defaultEdgeWidth: Double
    public var edgeWidthRange: ClosedRange<Double>
    /// How long the click that follows a tap is swallowed.
    public var clickSwallowWindow: TimeInterval
    public var sensitivityRange: ClosedRange<Double>
    /// How much the movement along the edge has to outweigh the movement across it.
    public var axisDominance: Double

    public init(
        tapMaxDuration: TimeInterval = 0.30,
        tapMaxTravel: Double = 0.03,
        slideMinTravel: Double = 0.03,
        stepDistance: Double = 0.08,
        defaultEdgeWidth: Double = 0.18,
        edgeWidthRange: ClosedRange<Double> = 0.10...0.30,
        clickSwallowWindow: TimeInterval = 0.35,
        sensitivityRange: ClosedRange<Double> = 0.25...4,
        axisDominance: Double = 1.5
    ) {
        self.tapMaxDuration = tapMaxDuration
        self.tapMaxTravel = tapMaxTravel
        self.slideMinTravel = slideMinTravel
        self.stepDistance = stepDistance
        self.defaultEdgeWidth = defaultEdgeWidth
        self.edgeWidthRange = edgeWidthRange
        self.clickSwallowWindow = clickSwallowWindow
        self.sensitivityRange = sensitivityRange
        self.axisDominance = axisDominance
    }

    public static let standard = Thresholds()
}
