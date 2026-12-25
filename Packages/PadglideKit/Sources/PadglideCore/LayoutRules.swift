import Foundation

public extension Layer {
    func canAdd(to edge: Edge) -> Bool {
        self[edge].count < edge.maxFields
    }

    /// Puts a field at the end of the edge, or before the first one. Returns `nil` when the edge is full.
    @discardableResult
    mutating func add(_ action: ActionRef, to edge: Edge, atStart: Bool = false) -> UUID? {
        guard canAdd(to: edge) else { return nil }
        let field = Field(action: action)
        self[edge].insert(field, at: atStart ? 0 : self[edge].count)
        return field.id
    }

    mutating func remove(_ id: UUID) {
        guard let location = location(of: id) else { return }
        self[location.edge].remove(at: location.index)
    }

    /// Moves a field so that it ends up at `index` of `edge`, clamped to the edge.
    /// Returns `false` and changes nothing when the other edge is full or the field is unknown.
    @discardableResult
    mutating func move(_ id: UUID, to edge: Edge, at index: Int) -> Bool {
        guard let source = location(of: id), source.edge == edge || canAdd(to: edge) else { return false }
        let field = self[source.edge].remove(at: source.index)
        self[edge].insert(field, at: min(max(index, 0), self[edge].count))
        return true
    }

    /// Puts another action on a field. Switching between a key and a slider resets the slider settings.
    mutating func replaceAction(of id: UUID, with action: ActionRef) {
        guard let (edge, index) = location(of: id) else { return }
        var field = self[edge][index]
        if isSlider(field.action) != isSlider(action) {
            field.sensitivity = 1
            field.isInverted = false
        }
        field.action = action
        self[edge][index] = field
    }

    func location(of id: UUID) -> (edge: Edge, index: Int)? {
        for edge in Edge.allCases {
            if let index = self[edge].firstIndex(where: { $0.id == id }) {
                return (edge, index)
            }
        }
        return nil
    }

    private func isSlider(_ action: ActionRef) -> Bool {
        if case .slider = ActionCatalog.descriptor(action.id)?.kind { true } else { false }
    }
}

/// Where a chosen action goes. Fixed when the choice begins, whatever is selected when it ends.
public enum ActionTarget: Equatable, Sendable {
    case newField(layer: UUID, edge: Edge, atStart: Bool = false)
    case field(UUID)
}

public extension Config {
    /// Returns the field that carries the action now. `nil`, and nothing changes, if the layer or the field
    /// no longer exists or the edge is full.
    @discardableResult
    mutating func apply(_ action: ActionRef, to target: ActionTarget) -> UUID? {
        switch target {
        case let .newField(layerID, edge, atStart):
            guard let index = layers.firstIndex(where: { $0.id == layerID }) else { return nil }
            return layers[index].add(action, to: edge, atStart: atStart)
        case let .field(id):
            guard let index = layers.firstIndex(where: { $0.location(of: id) != nil }) else { return nil }
            layers[index].replaceAction(of: id, with: action)
            return id
        }
    }

    /// A new layer needs at least one modifier and a combination that is still free.
    func canAddLayer(with modifiers: ModifierSet) -> Bool {
        !modifiers.isEmpty && layer(for: modifiers) == nil
    }

    /// What a new layer gets, `nil` if every combination has a layer already.
    var firstFreeModifiers: ModifierSet? {
        let preferred: [ModifierSet] = [.option, .control, [.shift, .command]]
        let all = (1...15).map { ModifierSet(rawValue: $0) }
        return (preferred + all).first(where: canAddLayer)
    }

    /// What an import makes of this configuration: the layers and the width of the edges come from the file.
    /// Whether the app is switched on, and how it answers, stays as it is.
    func takingLayout(of imported: Config) -> Config {
        var config = self
        config.layers = imported.layers
        config.edgeWidth = imported.edgeWidth
        return config
    }

    /// Cleans up what the interface never produces: surplus fields, unknown actions, wrong parameters,
    /// duplicate, empty or undefined modifiers, identifiers that occur twice. `removedFields` counts fields of the
    /// layers that are kept. New identifiers and removed undefined modifiers do not count, because nothing is lost.
    func sanitized() -> (config: Config, removedFields: Int, removedLayers: Int) {
        var removedFields = 0
        var taken = Set<ModifierSet>()
        var ids = Set<UUID>()
        func unique(_ id: UUID) -> UUID {
            let unique = ids.contains(id) ? UUID() : id
            ids.insert(unique)
            return unique
        }
        let kept = layers.compactMap { layer -> Layer? in
            var layer = layer
            layer.modifiers.formIntersection(.all)
            guard !layer.modifiers.isEmpty, taken.insert(layer.modifiers).inserted else { return nil }
            layer.id = unique(layer.id)
            for edge in Edge.allCases {
                // Unusable fields go first, so that they do not take the place of usable ones.
                let usable = layer[edge].filter { ActionCatalog.parameterMatches($0.action) }
                let fitting = Array(usable.prefix(edge.maxFields))
                removedFields += layer[edge].count - fitting.count
                layer[edge] = fitting.map { field in
                    var field = field
                    field.id = unique(field.id)
                    return field
                }
            }
            return layer
        }
        var config = self
        config.layers = kept.isEmpty ? Config.standard.layers : kept
        return (config, removedFields, layers.count - kept.count)
    }
}
