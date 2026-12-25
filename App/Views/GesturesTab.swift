import Observation
import PadglideCore
import SwiftUI

/// An edge of the trackpad. SwiftUI has an `Edge` of its own.
typealias PadEdge = PadglideCore.Edge

/// What is selected and open in the interface, and the changes the user makes there.
/// The popover and the window each have their own.
@MainActor @Observable
final class GesturesState {
    /// The open action list.
    struct Picker {
        let edge: PadEdge
        let target: ActionTarget
        let actions: [ActionDescriptor]
        var selection = ActionSelection()
    }

    let model: AppModel
    /// What the trackpad reports while the interface is open.
    let live: LiveInput
    var layerID: UUID?
    var fieldID: UUID?
    var picker: Picker?
    /// Follows the setting "Reduce motion".
    var reducesMotion = false

    init(model: AppModel) {
        self.model = model
        live = LiveInput(model: model)
    }

    /// The selected layer. A configuration always has at least one.
    var layer: Layer {
        model.config.layers.first { $0.id == layerID } ?? model.config.layers[0]
    }

    /// The modifier keys of the selected layer are held, so the picture shows what the fingers do.
    var isLayerHeld: Bool { !live.modifiers.isEmpty && live.modifiers == layer.modifiers }

    /// The selected field and where it lies. `nil` as well if the field is gone or belongs to another layer.
    var field: (edge: PadEdge, index: Int, field: Field)? {
        guard let fieldID, let hit = model.config.field(fieldID), hit.layer.id == layer.id else { return nil }
        return (hit.edge, hit.index, hit.field)
    }

    // MARK: Fields

    func move(_ id: UUID, to edge: PadEdge, at index: Int) {
        edit { $0.move(id, to: edge, at: index) }
    }

    func removeSelectedField() {
        guard let id = field?.field.id else { return }
        edit { $0.remove(id) }
        fieldID = nil
    }

    /// For the sliders of a field, which follow the pointer and must not be animated.
    func adjustSelectedField(_ change: (inout Field) -> Void) {
        guard let (edge, index, _) = field,
              let layerIndex = model.config.layers.firstIndex(where: { $0.id == layer.id }) else { return }
        change(&model.config.layers[layerIndex][edge][index])
    }

    private func edit(_ change: (inout Layer) -> Void) {
        guard let index = model.config.layers.firstIndex(where: { $0.id == layer.id }) else { return }
        var edited = model.config.layers[index]
        change(&edited)
        withAnimation(.arranging(reducesMotion)) { model.config.layers[index] = edited }
    }

    // MARK: Layers

    func select(_ layer: Layer) {
        withAnimation(.arranging(reducesMotion)) {
            layerID = layer.id
            fieldID = nil
        }
    }

    func addLayer() {
        guard let modifiers = model.config.firstFreeModifiers else { return }
        let layer = Layer(modifiers: modifiers)
        withAnimation(.arranging(reducesMotion)) { model.config.layers.append(layer) }
        select(layer)
    }

    func setModifiers(_ modifiers: ModifierSet) {
        guard model.config.canAddLayer(with: modifiers),
              let index = model.config.layers.firstIndex(where: { $0.id == layer.id }) else { return }
        model.config.layers[index].modifiers = modifiers
    }

    /// The last layer stays.
    func removeLayer() {
        guard model.config.layers.count > 1 else { return }
        let id = layer.id
        withAnimation(.arranging(reducesMotion)) {
            model.config.layers.removeAll { $0.id == id }
            layerID = nil
            fieldID = nil
        }
    }

    // MARK: Action list

    /// With `replacing`, the chosen action goes to that field, otherwise to a new one.
    /// A new field goes to the end of its edge, or with `atStart` before the first one.
    func openPicker(for edge: PadEdge, atStart: Bool = false, replacing id: UUID? = nil) {
        withAnimation(.sliding(reducesMotion)) {
            picker = Picker(
                edge: edge,
                target: id.map { .field($0) } ?? .newField(layer: layer.id, edge: edge, atStart: atStart),
                actions: model.availableActions
            )
        }
    }

    /// One step back, from the first step to the fields.
    func goBack() {
        leaveStep { $0.back() }
    }

    /// Escape clears the search text, or else goes one step back. Returns `false` if there is nothing to go back
    /// from; then it is up to the popover or the window.
    func escape() -> Bool {
        guard picker != nil else { return false }
        leaveStep { $0.escape() }
        return true
    }

    /// Closes the action list if `step` finds nothing to go back to.
    private func leaveStep(_ step: (inout ActionSelection) -> Bool) {
        guard var picker else { return }
        let isStillOpen = step(&picker.selection)
        withAnimation(.sliding(reducesMotion)) { self.picker = isStillOpen ? picker : nil }
    }

    func choose(_ descriptor: ActionDescriptor) {
        if descriptor.parameter.isPath {
            guard !model.keepsPopoverOpen else { return }
            model.keepsPopoverOpen = true
            PathDialog.open(for: descriptor.parameter) { [self] path in
                model.keepsPopoverOpen = false
                if let path { finish(ActionRef(id: descriptor.id, parameter: .path(path))) }
            }
        } else {
            advance { $0.choose(descriptor) }
        }
    }

    func finish(_ action: ActionRef) {
        advance { $0.finish(action) }
    }

    private func advance(_ step: (inout ActionSelection) -> ActionRef?) {
        guard var picker else { return }
        if let action = step(&picker.selection) {
            withAnimation(.sliding(reducesMotion)) {
                self.picker = nil
            } completion: { [self] in
                // Only now, so that the user sees how the fields rearrange.
                apply(action, to: picker.target)
            }
        } else {
            withAnimation(.sliding(reducesMotion)) { self.picker = picker }
        }
    }

    /// Meanwhile the user may have selected another layer, or removed the one that the action was chosen for.
    private func apply(_ action: ActionRef, to target: ActionTarget) {
        var config = model.config
        guard let id = config.apply(action, to: target) else { return }
        withAnimation(.arranging(reducesMotion)) { model.config = config }
        guard case let .newField(layerID, _, _) = target else { return }
        if layerID == layer.id { fieldID = id }
        model.tick()
    }
}

/// The layers, the picture of the trackpad and the selected field.
struct GesturesTab: View {
    @Bindable var state: GesturesState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LayerBar(state: state)
            TrackpadView(
                layer: state.layer,
                selection: $state.fieldID,
                live: state.isLayerHeld ? state.live : nil,
                edgeWidth: state.model.config.edgeWidth,
                onAdd: { state.openPicker(for: $0.edge, atStart: $0.atStart) },
                onMove: state.move
            )
            FieldDetail(state: state)
        }
    }
}

// MARK: - Shared looks

extension Animation {
    /// For everything that changes the arrangement of the fields. `nil` if the user wants less motion: then the
    /// fields take their new places at once, and only what comes and goes is faded.
    static func arranging(_ reducesMotion: Bool) -> Animation? {
        reducesMotion ? nil : .spring(response: 0.38, dampingFraction: 0.72)
    }

    /// For the way to the action list and back: a spring like the one of the fields, but without a bounce.
    static func sliding(_ reducesMotion: Bool) -> Animation? {
        reducesMotion ? nil : .smooth(duration: 0.3)
    }
}

extension AnyTransition {
    /// Brings its own animation, so that it also works where nothing else is animated.
    static let crossfade = AnyTransition.opacity.animation(.easeInOut(duration: 0.2))
}

/// One line of a card, with room for a note below it.
struct CardRow<Content: View>: View {
    var note: LocalizedStringKey?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) { content }
            if let note {
                Text(note)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }
}

struct SwitchRow: View {
    let title: LocalizedStringKey
    @Binding var isOn: Bool
    var note: LocalizedStringKey?

    var body: some View {
        CardRow(note: note) {
            Text(title)
            Spacer()
            Toggle(title, isOn: $isOn)
                .toggleStyle(.switch)
                .labelsHidden()
                .controlSize(.small)
        }
    }
}

/// A slider with its value beside it.
struct SliderRow: View {
    let title: LocalizedStringKey
    @Binding var value: Double
    let range: ClosedRange<Double>
    /// The value as it is shown and as VoiceOver reads it.
    let valueText: Text

    var body: some View {
        CardRow {
            Text(title)
            Spacer()
            Slider(value: $value, in: range) { Text(title) }
                .labelsHidden()
                .controlSize(.small)
                .frame(width: 120)
                .accessibilityValue(valueText)
            valueText
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 40, alignment: .trailing)
                .accessibilityHidden(true)
        }
    }
}
