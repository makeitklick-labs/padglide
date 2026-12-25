import PadglideCore

/// Why an action cannot work right now. `key` names the text in the string catalog.
public enum UnavailableReason: String, CaseIterable {
    /// The output device has no volume control or cannot be muted.
    case noVolumeControl
    case noBuiltInDisplay
    case keyboardBacklight
    case noPlayer
    /// The shortcut is switched off in System Settings.
    case shortcutDisabled
    /// There is no app, file, folder or shortcut to act on.
    case targetMissing
    /// The system did not take the command.
    case commandFailed
    /// The field has a wrong or missing parameter or an unknown action.
    case invalidSetting

    public var key: String { "reason.\(rawValue)" }
}

public extension ActionCatalog {
    /// Whether the action is offered for selection. Only hardware that this Mac lacks hides an action;
    /// everything else reports that it is not available when it is used.
    static func isAvailable(_ id: ActionID, ports: SystemPorts) -> Bool {
        switch id.rawValue {
        case "brightness": ports.brightness.display != nil
        case "keyboardBrightness": ports.brightness.keyboard != nil
        default: true
        }
    }
}
