import Foundation

/// A finger that lies on the trackpad. Coordinates run from 0 to 1, the origin is at the bottom left.
public struct Touch: Codable, Equatable, Sendable {
    public var id: Int32
    public var x: Double
    public var y: Double

    public init(id: Int32, x: Double, y: Double) {
        self.id = id
        self.x = x
        self.y = y
    }
}

/// All fingers that lie on the trackpad at one moment.
public struct TouchFrame: Codable, Equatable, Sendable {
    public var time: TimeInterval
    public var touches: [Touch]

    public init(time: TimeInterval, touches: [Touch]) {
        self.time = time
        self.touches = touches
    }
}

public enum EngineInput: Codable, Equatable, Sendable {
    case frame(TouchFrame)
    /// The modifiers that are held from now on.
    case modifiers(ModifierSet)
    /// A key other than a modifier was pressed.
    case keyDown
    case mouseButton(isDown: Bool)
}

/// What the engine recognised. The identifiers are those of the fields.
public enum GestureEvent: Equatable, Sendable {
    /// A finger lies in a field and the modifiers match.
    case armed
    /// It is over without anything having been recognised.
    case disarmed
    /// A slide or a tap was recognised. The pointer is held from here on.
    case began(UUID)
    /// Travel since the last frame as a fraction of the edge's length, positive is up or right.
    case slide(UUID, delta: Double)
    /// Trigger the key.
    case fire(UUID)
    case ended(UUID)
}

/// Turns finger positions, modifiers, keys and the mouse button into gestures.
///
/// A gesture starts in exactly two moments: when a single finger lands while the modifiers of a layer are held,
/// or when a modifier is pressed while a single finger already rests. In all other moments
/// (a lock ends, a modifier is released, the configuration changes) nothing starts.
public final class GestureEngine {
    /// Applies from the next input on. If a change takes away the field of a running gesture, its closing event
    /// comes only with that input. Callers who need it immediately call `reset()`.
    public var config: Config

    private let thresholds: Thresholds
    /// Width of the trackpad divided by its height.
    private let aspectRatio: Double

    private var modifiers: ModifierSet = []
    private var isButtonDown = false
    /// A key was pressed; holds until all modifiers are released.
    private var isBlockedByKey = false
    /// The fingers on the trackpad cannot start anything any more; holds until all of them are lifted.
    private var isContactSpent = false
    /// The last frame, `nil` until one arrives after the start or a reset.
    private var frame: TouchFrame?
    /// When the finger landed, `nil` if it was already down in the first frame after the start or a reset.
    private var touchdown: TimeInterval?
    private var gesture: Gesture?

    private struct Gesture {
        let field: Field
        let edge: Edge
        let isKey: Bool
        /// Where the finger was when the gesture started. It may have landed elsewhere, before the modifiers.
        let start: Touch
        var last: Touch
        /// The largest distance from the start so far. Only kept for keys.
        var maxTravel = 0.0
        var isSliding = false

        /// Movement along and across the edge, in fractions of the trackpad.
        func movement(from origin: Touch, to touch: Touch) -> (along: Double, across: Double) {
            let (dx, dy) = (touch.x - origin.x, touch.y - origin.y)
            return edge.isHorizontal ? (dx, dy) : (dy, dx)
        }
    }

    public init(config: Config, thresholds: Thresholds = .standard, aspectRatio: Double = 1.625) {
        self.config = config
        self.thresholds = thresholds
        self.aspectRatio = aspectRatio
    }

    public func handle(_ input: EngineInput) -> [GestureEvent] {
        let outdated = isGestureOutdated ? cancel() : []
        return outdated + process(input)
    }

    /// Ends what is running and forgets touches and locks. Held modifiers and a pressed button are
    /// facts that do not depend on the touch source; they stay.
    public func reset() -> [GestureEvent] {
        frame = nil
        isBlockedByKey = false
        isContactSpent = false
        return cancel()
    }

    // MARK: Inputs

    private func process(_ input: EngineInput) -> [GestureEvent] {
        switch input {
        case let .frame(frame):
            return process(frame)
        case let .modifiers(modifiers):
            return process(modifiers)
        case .keyDown:
            guard !modifiers.isEmpty else { return [] }
            isBlockedByKey = true
            return cancel()
        case let .mouseButton(isDown):
            isButtonDown = isDown
            guard isDown else { return [] }
            isContactSpent = frame?.touches.isEmpty == false
            return cancel()
        }
    }

    private func process(_ newFrame: TouchFrame) -> [GestureEvent] {
        let previousFrame = frame
        let previous = previousFrame?.touches ?? []
        frame = newFrame
        guard let touch = newFrame.touches.first else {
            isContactSpent = false
            return lift(at: newFrame.time)
        }
        // A different finger without an empty frame in between is not a clean lift, so it counts as a second one.
        let isSameContact = previous.isEmpty || previous.contains { $0.id == touch.id }
        guard newFrame.touches.count == 1, isSameContact else {
            isContactSpent = true
            return cancel()
        }
        if isButtonDown { isContactSpent = true }
        guard previous.isEmpty else { return track(touch) }
        touchdown = previousFrame == nil ? nil : newFrame.time
        return start(isLanding: true)
    }

    private func process(_ newModifiers: ModifierSet) -> [GestureEvent] {
        guard newModifiers != modifiers else { return [] }
        let isPress = !newModifiers.isSubset(of: modifiers)
        let endsSlide = gesture?.isSliding == true
        modifiers = newModifiers
        if newModifiers.isEmpty { isBlockedByKey = false }
        let ending = cancel()
        // Keys never come up at the same instant: letting go of one must not start the layer of the others.
        return isPress && !endsSlide ? ending + start(isLanding: false) : ending
    }

    // MARK: The gesture

    /// Starts a gesture with the finger where it is now, if everything fits.
    ///
    /// A finger that lands outside the fields is spent. One that a modifier press finds outside is not:
    /// the press may be the first half of a chord whose layer has a field there.
    private func start(isLanding: Bool) -> [GestureEvent] {
        guard config.isEnabled, !modifiers.isEmpty, let layer = config.layer(for: modifiers),
              let touches = frame?.touches, touches.count == 1, let touch = touches.first
        else { return [] }
        guard let (edge, _, field) = FieldLocator.field(
                  atX: touch.x, y: touch.y, in: layer, edgeWidth: config.edgeWidth
              ),
              let kind = ActionCatalog.descriptor(field.action.id)?.kind
        else {
            if isLanding { isContactSpent = true }
            return []
        }
        guard !isContactSpent, !isBlockedByKey else { return [] }
        gesture = Gesture(field: field, edge: edge, isKey: kind == .key, start: touch, last: touch)
        return [.armed]
    }

    private func track(_ touch: Touch) -> [GestureEvent] {
        guard let current = gesture else { return [] }
        gesture?.last = touch

        if current.isSliding {
            let delta = current.movement(from: current.last, to: touch).along
            return delta == 0 ? [] : [.slide(current.field.id, delta: delta)]
        }
        let (along, across) = current.movement(from: current.start, to: touch)
        // A corner belongs to top or bottom, but a slide along the side edge that starts there is meant for the
        // slider beside it. What runs along the side edge runs across the upper or lower one.
        let side = sideSlider(for: current)
        let sideDirection = side.map { self.direction(along: across, across: along, edge: $0.edge) }
        if let side, sideDirection == .along {
            gesture = Gesture(
                field: side.field, edge: side.edge, isKey: false, start: current.start, last: touch, isSliding: true
            )
            return [.began(side.field.id)]
        }
        if current.isKey {
            gesture?.maxTravel = max(current.maxTravel, hypot(along, across))
            return []
        }
        let direction = direction(along: along, across: across, edge: current.edge)
        let isAtEdge = FieldLocator.isInBand(of: current.edge, x: touch.x, y: touch.y, edgeWidth: config.edgeWidth)
        if !isAtEdge || direction == .across {
            if let side, sideDirection == .undecided,
               FieldLocator.isInBand(of: side.edge, x: touch.x, y: touch.y, edgeWidth: config.edgeWidth) {
                // Out of the upper or lower strip before the direction is certain: the side edge takes over.
                gesture = Gesture(field: side.field, edge: side.edge, isKey: false, start: current.start, last: touch)
                return []
            }
            // Ordinary pointer movement that happened to start at the edge.
            isContactSpent = true
            return cancel()
        }
        guard direction == .along else { return [] }
        gesture?.isSliding = true
        return [.began(current.field.id)]
    }

    /// The slider of the left or right edge that a gesture begun in a corner can turn into.
    private func sideSlider(for gesture: Gesture) -> (edge: Edge, field: Field)? {
        guard gesture.edge.isHorizontal, let layer = config.layer(for: modifiers),
              let side = FieldLocator.fieldBesideCorner(
                  atX: gesture.start.x, y: gesture.start.y, in: layer, edgeWidth: config.edgeWidth
              ),
              case .slider = ActionCatalog.descriptor(side.field.action.id)?.kind
        else { return nil }
        return (side.edge, side.field)
    }

    private enum Direction {
        case along, across, undecided
    }

    private func direction(along: Double, across: Double, edge: Edge) -> Direction {
        // Compared as distances on the trackpad, which is wider than it is high.
        let alongDistance = abs(along) * (edge.isHorizontal ? aspectRatio : 1)
        let acrossDistance = abs(across) * (edge.isHorizontal ? 1 : aspectRatio)
        if abs(along) >= thresholds.slideMinTravel, alongDistance >= thresholds.axisDominance * acrossDistance {
            return .along
        }
        if abs(across) >= thresholds.slideMinTravel, acrossDistance > alongDistance {
            return .across
        }
        return .undecided
    }

    /// The finger lifts. A tap lasts from touchdown to lift, no matter when the modifiers came,
    /// so a resting finger never taps.
    private func lift(at time: TimeInterval) -> [GestureEvent] {
        guard let current = gesture, current.isKey,
              let touchdown, time - touchdown < thresholds.tapMaxDuration,
              current.maxTravel < thresholds.tapMaxTravel
        else { return cancel() }
        gesture = nil
        let id = current.field.id
        return [.began(id), .fire(id), .ended(id)]
    }

    /// Ends the gesture without triggering anything.
    private func cancel() -> [GestureEvent] {
        guard let current = gesture else { return [] }
        gesture = nil
        return [current.isSliding ? .ended(current.field.id) : .disarmed]
    }

    /// Whether the configuration no longer has the gesture's field, with the same action at the same edge.
    private var isGestureOutdated: Bool {
        guard let gesture else { return false }
        guard config.isEnabled, let layer = config.layer(for: modifiers) else { return true }
        return !layer[gesture.edge].contains { $0.id == gesture.field.id && $0.action == gesture.field.action }
    }
}
