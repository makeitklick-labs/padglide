import Foundation
import Testing
@testable import PadglideCore

private let date = Date(timeIntervalSince1970: 1_000)

private func log(_ activities: [EngineActivity]) -> GestureLog {
    var log = GestureLog()
    for (index, activity) in activities.enumerated() { log.note(activity, at: date + Double(index)) }
    return log
}

@Test func logFollowsTheInputs() {
    let touch = Touch(id: 3, x: 0.2, y: 0.4)
    let log = log([.input(.modifiers(.option)), .input(.frame(TouchFrame(time: 1, touches: [touch]))), .input(.keyDown)])
    #expect(log.input.modifiers == .option)
    #expect(log.input.touches == [touch])
    #expect(log.entries.isEmpty)
}

@Test func logKeepsTheLastTenEventsNewestFirst() {
    let ids = (0..<12).map { _ in UUID() }
    let log = log(ids.map { .event(.fire($0)) })
    #expect(log.entries.map(\.event) == ids.suffix(10).reversed().map { .fire($0) })
    #expect(log.entries.first?.date == date + 11)
    #expect(Set(log.entries.map(\.id)).count == 10)
}

/// A slide sends an event with every frame, which would push everything else out.
@Test func logTakesARunOfSlidesAsOne() {
    let (first, second) = (UUID(), UUID())
    let log = log([
        .event(.began(first)), .event(.slide(first, delta: 0.1)),
        .input(.keyDown), .event(.slide(first, delta: 0.2)),
        .event(.slide(second, delta: 0.3)), .event(.ended(second)),
    ])
    #expect(log.entries.map(\.event) == [
        .ended(second), .slide(second, delta: 0.3), .slide(first, delta: 0.1), .began(first),
    ])
}

@Test func logTellsThePhase() {
    let id = UUID()
    #expect(GestureLog().phase == .idle)
    #expect(log([.event(.armed)]).phase == .armed)
    #expect(log([.event(.armed), .event(.disarmed)]).phase == .idle)
    #expect(log([.event(.armed), .event(.began(id))]).phase == .running)
    #expect(log([.event(.armed), .event(.began(id)), .event(.slide(id, delta: 0.1))]).phase == .running)
    #expect(log([.event(.armed), .event(.began(id)), .event(.fire(id)), .event(.ended(id))]).phase == .idle)
}
