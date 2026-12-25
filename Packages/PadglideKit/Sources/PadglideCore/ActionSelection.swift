import Foundation

public extension ActionCatalog {
    /// The actions whose title contains the search text, by group in the order of `ActionGroup`.
    /// Groups without a hit are left out. An empty text finds everything.
    static func sections(
        of actions: [ActionDescriptor],
        matching search: String,
        title: (ActionDescriptor) -> String
    ) -> [(group: ActionGroup, actions: [ActionDescriptor])] {
        let search = search.trimmingCharacters(in: .whitespaces)
        let hits = actions.filter { search.isEmpty || title($0).localizedStandardContains(search) }
        return ActionGroup.allCases.compactMap { group in
            let members = hits.filter { $0.group == group }
            return members.isEmpty ? nil : (group, members)
        }
    }
}

/// The way through the action list: from the choice of an action, over what it needs to know, to the finished action.
public struct ActionSelection: Equatable, Sendable {
    /// Which half of a pair is being chosen.
    public enum Half: Hashable, Sendable {
        case forward
        case backward(after: ActionRef)
    }

    public struct Step: Equatable, Sendable {
        public fileprivate(set) var half: Half?
        /// The action whose parameter is asked for. `nil` while the list is shown.
        public fileprivate(set) var asksFor: ActionID?
        public fileprivate(set) var search = ""
    }

    private var steps = [Step()]

    public init() {}

    public var step: Step { steps[steps.count - 1] }

    public var search: String {
        get { step.search }
        set { steps[steps.count - 1].search = newValue }
    }

    /// The halves of a pair can only be keys.
    public func offers(_ descriptor: ActionDescriptor) -> Bool {
        step.half == nil || descriptor.kind == .key
    }

    /// Returns the action if nothing is left to ask, otherwise goes on to the next step.
    public mutating func choose(_ descriptor: ActionDescriptor) -> ActionRef? {
        switch descriptor.parameter {
        case .none:
            return finish(ActionRef(id: descriptor.id, parameter: .none))
        case .pair:
            steps.append(Step(half: .forward))
        default:
            steps.append(Step(half: step.half, asksFor: descriptor.id))
        }
        return nil
    }

    /// Takes an action with its parameter. Returns what the field is to carry, or `nil` if the second half of a pair
    /// is still missing or the parameter does not fit.
    public mutating func finish(_ action: ActionRef) -> ActionRef? {
        guard ActionCatalog.parameterMatches(action) else { return nil }
        switch step.half {
        case nil:
            return action
        case .forward:
            // From the second half, the way back leads to the list and not to a prompt that is already answered.
            if step.asksFor != nil { steps.removeLast() }
            steps.append(Step(half: .backward(after: action)))
            return nil
        case let .backward(forward):
            return ActionRef(
                id: ActionID(rawValue: "customPair"), parameter: .pair(forward: forward, backward: action)
            )
        }
    }

    /// Returns `false` at the first step, where going back means to leave the list.
    public mutating func back() -> Bool {
        guard steps.count > 1 else { return false }
        steps.removeLast()
        return true
    }

    /// Clears the search text or else goes one step back. Returns `false` if there is neither.
    public mutating func escape() -> Bool {
        if step.asksFor == nil, !search.isEmpty {
            search = ""
            return true
        }
        return back()
    }
}

public extension ActionParameter {
    /// Schemes that are followed by something other than `//`.
    private static let schemesWithoutSlashes: Set<String> = [
        "mailto", "tel", "sms", "facetime", "facetime-audio", "spotify", "x-apple.systempreferences",
    ]

    /// A link from what the user typed, or `nil` if it is not a URL with a scheme. Web addresses need a host as well.
    /// In `localhost:3000`, what looks like a scheme is a host, so a scheme has to be followed by `//` or be known.
    static func typedLink(_ text: String) -> ActionParameter? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: text), let scheme = url.scheme?.lowercased() else { return nil }
        let hasSlashes = text.dropFirst(scheme.count).hasPrefix("://")
        if ["http", "https"].contains(scheme) {
            guard hasSlashes, let host = url.host(), !host.isEmpty else { return nil }
        } else {
            guard hasSlashes || schemesWithoutSlashes.contains(scheme) else { return nil }
        }
        return .link(text)
    }
}
