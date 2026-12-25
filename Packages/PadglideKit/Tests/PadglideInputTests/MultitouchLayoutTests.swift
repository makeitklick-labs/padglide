import CMultitouch
import Testing
@testable import PadglideInput

struct MultitouchLayoutTests {
    /// The framework hands over an array of these; a wrong stride would garble every finger after the first.
    @Test func touchRecordKeepsItsStride() {
        #expect(MemoryLayout<MTTouch>.stride == 96)
    }
}
