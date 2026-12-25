import Foundation

public enum SliderStyle: Sendable {
    case continuous, stepped
}

/// How an action is operated: keys are tapped, sliders are slid.
public enum ActionKind: Equatable, Sendable {
    case key
    case slider(SliderStyle)
}

public enum ActionGroup: String, CaseIterable, Sendable {
    case slider, music, screen, mac, edit, tabsAndWindows, open, other

    public var titleKey: String { "group.\(rawValue)" }
}

/// What the user has to supply for an action.
public enum ParameterKind: Sendable {
    case none, screenshot, application, file, folder, link, keyCombo, text, shortcutName, pair
}

public struct ActionDescriptor: Sendable {
    public let id: ActionID
    public let group: ActionGroup
    public let kind: ActionKind
    /// SF Symbol name, available on macOS 14.
    public let symbol: String
    public let titleKey: String
    public let parameter: ParameterKind

    public init(
        id: ActionID,
        group: ActionGroup,
        kind: ActionKind,
        symbol: String,
        titleKey: String,
        parameter: ParameterKind
    ) {
        self.id = id
        self.group = group
        self.kind = kind
        self.symbol = symbol
        self.titleKey = titleKey
        self.parameter = parameter
    }
}

/// Every action that can be put on a field.
public enum ActionCatalog {
    public static let all: [ActionDescriptor] = [
        // slider
        entry("volume", .slider, .slider(.continuous), "speaker.wave.2.fill"),
        entry("brightness", .slider, .slider(.continuous), "sun.max.fill"),
        entry("keyboardBrightness", .slider, .slider(.continuous), "light.max"),
        entry("scroll", .slider, .slider(.continuous), "arrow.up.and.down"),
        entry("trackPosition", .slider, .slider(.continuous), "waveform"),
        entry("zoom", .slider, .slider(.stepped), "plus.magnifyingglass"),
        entry("switchApps", .slider, .slider(.stepped), "square.on.square"),
        entry("switchTabs", .slider, .slider(.stepped), "rectangle.stack"),
        entry("switchDesktops", .slider, .slider(.stepped), "rectangle.split.3x1"),
        entry("undoRedo", .slider, .slider(.stepped), "arrow.uturn.backward.circle"),
        entry("customPair", .slider, .slider(.stepped), "arrow.left.arrow.right", .pair),

        // music
        entry("playPause", .music, .key, "playpause.fill"),
        entry("nextTrack", .music, .key, "forward.end.fill"),
        entry("previousTrack", .music, .key, "backward.end.fill"),
        entry("mute", .music, .key, "speaker.slash.fill"),

        // screen
        entry("displaySleep", .screen, .key, "moon.zzz.fill"),
        entry("lockScreen", .screen, .key, "lock.fill"),
        entry("screenshot", .screen, .key, "camera.viewfinder", .screenshot),

        // mac
        entry("missionControl", .mac, .key, "rectangle.3.group"),
        entry("appWindows", .mac, .key, "macwindow.on.rectangle"),
        entry("showDesktop", .mac, .key, "menubar.dock.rectangle"),
        entry("spotlight", .mac, .key, "magnifyingglass"),

        // edit
        entry("copy", .edit, .key, "doc.on.doc"),
        entry("paste", .edit, .key, "doc.on.clipboard"),
        entry("cut", .edit, .key, "scissors"),
        entry("undo", .edit, .key, "arrow.uturn.backward"),
        entry("redo", .edit, .key, "arrow.uturn.forward"),
        entry("selectAll", .edit, .key, "selection.pin.in.out"),

        // tabsAndWindows
        entry("newTab", .tabsAndWindows, .key, "plus.square.on.square"),
        entry("closeTab", .tabsAndWindows, .key, "xmark.square"),
        entry("nextTab", .tabsAndWindows, .key, "arrow.right.square"),
        entry("back", .tabsAndWindows, .key, "chevron.backward"),
        entry("forward", .tabsAndWindows, .key, "chevron.forward"),
        entry("reload", .tabsAndWindows, .key, "arrow.clockwise"),
        entry("minimize", .tabsAndWindows, .key, "minus.square"),
        entry("fullscreen", .tabsAndWindows, .key, "arrow.up.left.and.arrow.down.right"),
        entry("lastApp", .tabsAndWindows, .key, "arrow.left.arrow.right.square"),

        // open
        entry("openApp", .open, .key, "square.grid.2x2", .application),
        entry("openFile", .open, .key, "doc", .file),
        entry("openFolder", .open, .key, "folder", .folder),
        entry("openLink", .open, .key, "link", .link),

        // other
        entry("customShortcut", .other, .key, "keyboard", .keyCombo),
        entry("typeText", .other, .key, "character.cursor.ibeam", .text),
        entry("runShortcut", .other, .key, "wand.and.stars", .shortcutName),
    ]

    private static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    public static func descriptor(_ id: ActionID) -> ActionDescriptor? {
        byID[id]
    }

    /// Whether the action is known and carries the kind of parameter it needs.
    public static func parameterMatches(_ action: ActionRef) -> Bool {
        guard let descriptor = descriptor(action.id) else { return false }
        switch (descriptor.parameter, action.parameter) {
        case (.none, .none), (.screenshot, .screenshot), (.link, .link), (.keyCombo, .keyCombo),
             (.text, .text), (.shortcutName, .shortcutName),
             (.application, .path), (.file, .path), (.folder, .path):
            return true
        case let (.pair, .pair(forward, backward)):
            // Both halves have to be keys. The only action that takes a pair is a slider,
            // so pairs cannot nest.
            return [forward, backward].allSatisfy { half in
                self.descriptor(half.id)?.kind == .key && parameterMatches(half)
            }
        default:
            return false
        }
    }

    private static func entry(
        _ id: String,
        _ group: ActionGroup,
        _ kind: ActionKind,
        _ symbol: String,
        _ parameter: ParameterKind = .none
    ) -> ActionDescriptor {
        ActionDescriptor(
            id: ActionID(rawValue: id),
            group: group,
            kind: kind,
            symbol: symbol,
            titleKey: "action.\(id)",
            parameter: parameter
        )
    }
}
