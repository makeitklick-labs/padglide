import Foundation

/// Marks the events that the app posts itself, so that it can tell them from the user's.
public enum SyntheticMarker {
    /// Goes into the event field `eventSourceUserData`.
    public static let value: Int64 = 0x5041_4447
}

/// Delivers what lies on the trackpad. All members are used on the main thread.
public protocol TouchSource: AnyObject {
    /// Always called on the main thread, and never after `stop()` has returned.
    /// The first frame after a start or restart is empty.
    var onFrame: ((TouchFrame) -> Void)? { get set }
    /// Width of the trackpad divided by its height.
    var aspectRatio: Double { get }
    /// Whether a trackpad is being read.
    var isRunning: Bool { get }
    /// Returns whether a trackpad is being read.
    @discardableResult func start() -> Bool
    func stop()
}

/// Reports the modifiers, key presses while any are held, and the mouse button. All members are used on the main
/// thread.
public protocol InputMonitoring: AnyObject {
    var onInput: ((EngineInput) -> Void)? { get set }
    /// Returns whether it is listening. Reports the modifiers that are held at that moment.
    @discardableResult func start() -> Bool
    func stop()
    /// Only these modifiers are held, other than what was reported last. Reports nothing itself; the next changes
    /// are measured against them.
    func correct(_ modifiers: ModifierSet)
}

/// Keeps the pointer still and keeps events from the other apps while a gesture runs.
public protocol PointerSuppressing: AnyObject {
    /// Remembers where the pointer is; a gesture may follow.
    func arm()
    /// No gesture followed.
    func disarm()
    /// Puts the pointer back to the remembered place and holds it from here on.
    func engage()
    /// Puts the pointer back again. Called with every frame while a gesture runs.
    func pin()
    func release()
    /// Swallows the click that macOS makes out of a tap on the trackpad.
    func swallowClicks(for seconds: TimeInterval)
}

public protocol HapticPerforming: AnyObject {
    /// One short tap that the finger on the trackpad feels.
    func tick()
}
