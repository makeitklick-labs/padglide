import Foundation

/// The modifier keys that activate a layer.
public struct ModifierSet: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let command = ModifierSet(rawValue: 1)
    public static let option = ModifierSet(rawValue: 2)
    public static let control = ModifierSet(rawValue: 4)
    public static let shift = ModifierSet(rawValue: 8)

    /// Every modifier there is. A file may contain other bits.
    static let all: ModifierSet = [.command, .option, .control, .shift]

    /// Key symbols in Apple's order: control, option, shift, command.
    public var symbols: String {
        let ordered: [(ModifierSet, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
        return ordered.filter { contains($0.0) }.map(\.1).joined()
    }
}

/// An edge strip of the trackpad.
public enum Edge: String, Codable, CaseIterable, Sendable {
    case top, bottom, left, right

    public var isHorizontal: Bool { self == .top || self == .bottom }
    public var maxFields: Int { isHorizontal ? 6 : 2 }
    public var titleKey: String { "edge.\(rawValue)" }
}

/// Identifier of an action in the catalog. Unknown identifiers can be represented.
public struct ActionID: RawRepresentable, Codable, Hashable, Sendable {
    public var rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
}

public struct KeyCombo: Codable, Hashable, Sendable {
    public var keyCode: UInt16
    public var modifiers: ModifierSet

    public init(keyCode: UInt16, modifiers: ModifierSet) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }
}

/// Which of the system screenshot shortcuts to press: ⇧⌘3, ⇧⌘4 or ⇧⌘5.
public enum ScreenshotMode: String, Codable, Sendable {
    case fullScreen, selection, toolbar
}

/// The additional data some actions need.
public indirect enum ActionParameter: Codable, Hashable, Sendable {
    case none
    case screenshot(ScreenshotMode)
    case path(String)
    case link(String)
    case keyCombo(KeyCombo)
    case text(String)
    case shortcutName(String)
    case pair(forward: ActionRef, backward: ActionRef)
}

/// An action together with its parameter.
public struct ActionRef: Codable, Hashable, Sendable {
    public var id: ActionID
    public var parameter: ActionParameter

    public init(id: ActionID, parameter: ActionParameter) {
        self.id = id
        self.parameter = parameter
    }
}

/// A piece of an edge that carries exactly one action.
public struct Field: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var action: ActionRef
    public var sensitivity: Double
    public var isInverted: Bool

    public init(id: UUID = UUID(), action: ActionRef, sensitivity: Double = 1, isInverted: Bool = false) {
        self.id = id
        self.action = action
        self.sensitivity = sensitivity
        self.isInverted = isInverted
    }
}

/// What the trackpad does while one combination of modifier keys is held.
public struct Layer: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var modifiers: ModifierSet
    public var top: [Field]
    public var bottom: [Field]
    public var left: [Field]
    public var right: [Field]

    public init(
        id: UUID = UUID(),
        modifiers: ModifierSet,
        top: [Field] = [],
        bottom: [Field] = [],
        left: [Field] = [],
        right: [Field] = []
    ) {
        self.id = id
        self.modifiers = modifiers
        self.top = top
        self.bottom = bottom
        self.left = left
        self.right = right
    }

    public subscript(edge: Edge) -> [Field] {
        get {
            switch edge {
            case .top: top
            case .bottom: bottom
            case .left: left
            case .right: right
            }
        }
        set {
            switch edge {
            case .top: top = newValue
            case .bottom: bottom = newValue
            case .left: left = newValue
            case .right: right = newValue
            }
        }
    }
}
