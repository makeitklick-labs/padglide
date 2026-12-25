import PadglideCore
import Testing
@testable import PadglideInput

struct TouchMappingTests {
    @Test func onlyStatesThreeAndFourCount() {
        let states: [(id: Int32, state: Int32, x: Float, y: Float)] = [
            (id: 1, state: 1, x: 0.1, y: 0.1),
            (id: 2, state: 3, x: 0.2, y: 0.2),
            (id: 3, state: 4, x: 0.3, y: 0.3),
            (id: 4, state: 5, x: 0.4, y: 0.4),
            (id: 5, state: 7, x: 0.5, y: 0.5),
        ]
        #expect(TouchMapping.frame(states: states, time: 1).touches.map(\.id) == [2, 3])
    }

    @Test func coordinatesPassThrough() {
        let frame = TouchMapping.frame(states: [(id: 7, state: 4, x: 0.25, y: 0.75)], time: 12.5)
        #expect(frame == TouchFrame(time: 12.5, touches: [Touch(id: 7, x: 0.25, y: 0.75)]))
    }

    /// Such a value would crash wherever it is turned into a whole number.
    @Test func contactsWithoutARealPositionAreLeftOut() {
        let states: [(id: Int32, state: Int32, x: Float, y: Float)] = [
            (id: 1, state: 4, x: .nan, y: 0.1),
            (id: 2, state: 4, x: 0.2, y: .infinity),
            (id: 3, state: 4, x: 0.3, y: 0.3),
        ]
        #expect(TouchMapping.frame(states: states, time: 1).touches.map(\.id) == [3])
    }

    /// The last callbacks of a contact still list the finger, as lifting (5) and gone (7).
    @Test func emptyFrameWhenAllLifted() {
        let lifting = TouchMapping.frame(states: [(id: 1, state: 5, x: 0.5, y: 0.5)], time: 1)
        let gone = TouchMapping.frame(states: [(id: 1, state: 7, x: 0.5, y: 0.5)], time: 2)
        let nothing = TouchMapping.frame(states: [], time: 3)
        #expect(lifting == TouchFrame(time: 1, touches: []))
        #expect(gone == TouchFrame(time: 2, touches: []))
        #expect(nothing == TouchFrame(time: 3, touches: []))
    }
}
