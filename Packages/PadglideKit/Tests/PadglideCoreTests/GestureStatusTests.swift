import Testing
@testable import PadglideCore

struct GestureStatusTests {
    private func status(
        isEnabled: Bool = true, isGranted: Bool = true, isListening: Bool = true, isReading: Bool = true
    ) -> GestureStatus {
        GestureStatus(
            isEnabled: isEnabled, isAccessibilityGranted: isGranted, isListening: isListening,
            isReadingTrackpad: isReading
        )
    }

    @Test func activeOnlyIfEverythingWorks() {
        #expect(status() == .active)
        #expect(status(isListening: false) == .notListening)
        #expect(status(isReading: false) == .noTrackpad)
    }

    /// The first thing the user would have to change comes first.
    @Test func whatIsMostInTheWayIsNamed() {
        #expect(status(isEnabled: false, isGranted: false, isListening: false, isReading: false) == .paused)
        // Without the permission nothing can listen.
        #expect(status(isGranted: false, isListening: false, isReading: false) == .permissionMissing)
        #expect(status(isListening: false, isReading: false) == .notListening)
    }
}
