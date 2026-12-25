/// Whether gestures can work at the moment, and if not, what is in the way. The interface shows it.
public enum GestureStatus: Equatable, Sendable {
    case active
    /// Switched off by the user.
    case paused
    case permissionMissing
    /// The permission is there, but nothing reports the modifier keys.
    case notListening
    /// No trackpad was found, or none delivers finger positions.
    case noTrackpad

    public init(isEnabled: Bool, isAccessibilityGranted: Bool, isListening: Bool, isReadingTrackpad: Bool) {
        // What the user would have to change first comes first.
        self = if !isEnabled {
            .paused
        } else if !isAccessibilityGranted {
            .permissionMissing
        } else if !isListening {
            .notListening
        } else if !isReadingTrackpad {
            .noTrackpad
        } else {
            .active
        }
    }
}
