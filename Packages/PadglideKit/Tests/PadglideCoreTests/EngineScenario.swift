import Foundation
@testable import PadglideCore

/// One step of a scripted trackpad session.
enum Step {
    case mods(ModifierSet)
    /// The first finger lands.
    case down(Double, Double)
    /// Another finger lands while the first one stays.
    case secondFinger(Double, Double)
    /// Two fingers land within the same frame.
    case twoDown(Double, Double, Double, Double)
    /// The first finger moves on a straight line, 0.01 per 10 ms.
    case move(to: Double, Double)
    /// The first finger lifts, any other one stays.
    case firstFingerUp
    /// All fingers lift. Without a finger on the trackpad this is an empty frame.
    case up
    case key
    case mouse(Bool)
    /// Time passes. Resting fingers keep delivering frames, one per 10 ms.
    case wait(Double)
}

/// Turns the steps into what the touch source and the modifier monitor would deliver.
func inputs(_ steps: [Step]) -> [EngineInput] {
    let frameInterval = 0.01
    let stepLength = 0.01
    var result: [EngineInput] = []
    var time: TimeInterval = 100
    var touches: [Touch] = []
    var nextID: Int32 = 1

    func land(_ x: Double, _ y: Double) {
        touches.append(Touch(id: nextID, x: x, y: y))
        nextID += 1
    }
    func emitFrame() {
        time += frameInterval
        result.append(.frame(TouchFrame(time: time, touches: touches)))
    }

    for step in steps {
        switch step {
        case let .mods(modifiers):
            result.append(.modifiers(modifiers))
        case let .down(x, y), let .secondFinger(x, y):
            land(x, y)
            emitFrame()
        case let .twoDown(x1, y1, x2, y2):
            land(x1, y1)
            land(x2, y2)
            emitFrame()
        case let .move(x, y):
            let start = touches[0]
            let count = max(1, Int((hypot(x - start.x, y - start.y) / stepLength).rounded()))
            for index in 1...count {
                let progress = Double(index) / Double(count)
                touches[0].x = start.x + (x - start.x) * progress
                touches[0].y = start.y + (y - start.y) * progress
                emitFrame()
            }
        case .firstFingerUp:
            touches.removeFirst()
            emitFrame()
        case .up:
            touches = []
            emitFrame()
        case .key:
            result.append(.keyDown)
        case let .mouse(isDown):
            result.append(.mouseButton(isDown: isDown))
        case let .wait(seconds):
            for _ in 0..<Int((seconds / frameInterval).rounded()) {
                if touches.isEmpty { time += frameInterval } else { emitFrame() }
            }
        }
    }
    return result
}

/// Runs the steps through a new engine that has already seen the trackpad empty.
func run(_ config: Config, _ steps: [Step]) -> [GestureEvent] {
    let engine = GestureEngine(config: config)
    return inputs([.up] + steps).flatMap(engine.handle)
}

/// Readable form of the events: fields by the name of their action, a run of slides as one "slide".
func outline(_ events: [GestureEvent], _ config: Config) -> [String] {
    func name(_ id: UUID) -> String { config.field(id)?.field.action.id.rawValue ?? "unknown" }
    var lines: [String] = []
    for event in events {
        switch event {
        case .armed: lines.append("armed")
        case .disarmed: lines.append("disarmed")
        case let .began(id): lines.append("began \(name(id))")
        case let .slide(id, _):
            let line = "slide \(name(id))"
            if lines.last != line { lines.append(line) }
        case let .fire(id): lines.append("fire \(name(id))")
        case let .ended(id): lines.append("ended \(name(id))")
        }
    }
    return lines
}

func slideDeltas(_ events: [GestureEvent]) -> [Double] {
    events.compactMap { if case let .slide(_, delta) = $0 { delta } else { nil } }
}
