import AppKit

/// The Accessibility permission. The app needs it to listen to keys, to hold back events and to post its own.
public enum Permissions {
    public static var isAccessibilityGranted: Bool { AXIsProcessTrusted() }

    /// Shows the system's request, unless the permission is granted.
    public static func requestAccessibility() {
        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue()
        _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
    }

    /// Opens Privacy & Security → Accessibility in System Settings.
    public static func openAccessibilitySettings() {
        let pane = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        guard let url = URL(string: pane) else { return }
        NSWorkspace.shared.open(url)
    }
}
