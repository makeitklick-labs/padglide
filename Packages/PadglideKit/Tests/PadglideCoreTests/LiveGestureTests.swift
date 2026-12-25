import Foundation
import Testing
@testable import PadglideCore

private func live(_ activities: [EngineActivity]) -> LiveGesture {
    var live = LiveGesture()
    activities.forEach { live.note($0) }
    return live
}

@Test func liveGestureFollowsTheFingersAndTheKeys() {
    let touch = Touch(id: 3, x: 0.2, y: 0.4)
    let live = live([.input(.modifiers(.option)), .input(.frame(TouchFrame(time: 1, touches: [touch])))])
    #expect(live.input.modifiers == .option)
    #expect(live.input.touches == [touch])
    #expect(live.slidingField == nil)
}

@Test func liveGestureKnowsTheFieldOfARunningSlide() {
    let id = UUID()
    #expect(live([.event(.armed), .event(.began(id))]).slidingField == id)
    #expect(live([.event(.began(id)), .event(.slide(id, delta: 0.1))]).slidingField == id)
}

@Test func liveGestureForgetsTheFieldWhenTheSlideEnds() {
    let id = UUID()
    #expect(live([.event(.began(id)), .event(.ended(id))]).slidingField == nil)
    #expect(live([.event(.began(id)), .event(.disarmed)]).slidingField == nil)
}

/// A tap is over at once, so it is counted instead of held.
@Test func liveGestureCountsTheTaps() {
    let (first, second) = (UUID(), UUID())
    var live = live([.event(.began(first)), .event(.fire(first)), .event(.ended(first))])
    #expect(live.lastTap?.field == first)
    #expect(live.lastTap?.count == 1)
    live.note(.event(.fire(second)))
    #expect(live.lastTap?.field == second)
    #expect(live.lastTap?.count == 2)
}

@Test func liveGestureWithoutATapHasNone() {
    #expect(live([.event(.armed), .event(.disarmed)]).lastTap == nil)
}
