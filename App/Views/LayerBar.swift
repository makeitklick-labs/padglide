import PadglideCore
import SwiftUI

/// The layers as chips with their keys, centred like the rest of the popover. A click selects one, a click on the
/// selected one opens its menu.
struct LayerBar: View {
    let state: GesturesState
    @State private var isMenuOpen = false

    var body: some View {
        let selectedID = state.layer.id
        FlowLayout(spacing: 6) {
            Text("While holding")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .padding(.vertical, 4)
            ForEach(state.model.config.layers) { layer in
                let isSelected = layer.id == selectedID
                Button {
                    if isSelected { isMenuOpen = true } else { state.select(layer) }
                } label: {
                    HStack(spacing: 4) {
                        Text(verbatim: layer.modifiers.symbols)
                            .font(.system(size: 13, weight: .medium))
                        // Says that a click opens a menu: other keys for this layer, or deleting it.
                        if isSelected {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 8, weight: .bold))
                                .opacity(0.85)
                        }
                    }
                        .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                        .padding(.horizontal, 10)
                        .frame(minWidth: 32, minHeight: 24)
                        .background(isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color.tile), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                // A layer comes and goes at its place, and the others make room.
                .transition(.scale(scale: 0.5).combined(with: .opacity))
                .help(isSelected ? Text("Change or delete this layer") : Text("Show this layer"))
                .accessibilityLabel(Text(verbatim: layer.modifiers.symbols))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .popover(isPresented: isSelected ? $isMenuOpen : .constant(false), arrowEdge: .bottom) {
                    LayerMenu(state: state) { isMenuOpen = false }
                }
            }
            if state.model.config.firstFreeModifiers != nil {
                Button(action: state.addLayer) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 24, height: 24)
                        .background(Color.tile, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help(Text("Add a layer for other modifier keys"))
                .accessibilityLabel(Text("Add a layer for other modifier keys"))
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Changes the modifier keys of the selected layer or deletes it.
struct LayerMenu: View {
    let state: GesturesState
    let close: () -> Void
    @State private var asksForDeletion: Bool
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    private static let modifiers: [(modifier: ModifierSet, name: LocalizedStringKey)] = [
        (.control, "Control"), (.option, "Option"), (.shift, "Shift"), (.command, "Command"),
    ]

    init(state: GesturesState, asksForDeletion: Bool = false, close: @escaping () -> Void) {
        self.state = state
        self.close = close
        _asksForDeletion = State(initialValue: asksForDeletion)
    }

    var body: some View {
        // The question takes the place of the keys instead of standing below them. So the menu keeps its size,
        // and the change can be a soft one: a popover that grows does so in one jump.
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Self.modifiers, id: \.modifier) { modifier, name in
                let toggled = state.layer.modifiers.symmetricDifference(modifier)
                Toggle(isOn: Binding(
                    get: { state.layer.modifiers.contains(modifier) },
                    set: { _ in state.setModifiers(toggled) }
                )) {
                    HStack(spacing: 6) {
                        KeyCaps(modifiers: modifier)
                        Text(name)
                    }
                }
                // No layer without modifiers, and no two layers with the same ones.
                .disabled(!state.model.config.canAddLayer(with: toggled))
            }
            Divider()
            Button("Delete layer…", role: .destructive) { ask(true) }
                .disabled(state.model.config.layers.count == 1)
        }
        .opacity(asksForDeletion ? 0 : 1)
        .scaleEffect(asksForDeletion ? 0.94 : 1)
        .disabled(asksForDeletion)
        .accessibilityHidden(asksForDeletion)
        .overlay {
            if asksForDeletion {
                VStack(spacing: 14) {
                    Image(systemName: "trash")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(.red)
                        .accessibilityHidden(true)
                    Text("Delete this layer with all its fields?")
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        Button("Cancel") { ask(false) }
                        Button("Delete", role: .destructive) {
                            close()
                            state.removeLayer()
                        }
                    }
                }
                .transition(.scale(scale: 1.06).combined(with: .opacity))
            }
        }
        .font(.system(size: 12))
        .padding(12)
        .frame(width: 210, alignment: .leading)
    }

    private func ask(_ asks: Bool) {
        withAnimation(reducesMotion ? nil : .smooth(duration: 0.25)) { asksForDeletion = asks }
    }
}

/// Modifier keys, each drawn as a key.
struct KeyCaps: View {
    let modifiers: ModifierSet

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(modifiers.symbols), id: \.self) { symbol in
                Text(String(symbol))
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 22, height: 22)
                    .background(Color(nsColor: .controlColor), in: RoundedRectangle(cornerRadius: 6))
                    .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.quaternary, lineWidth: 0.5) }
                    .shadow(color: .black.opacity(0.2), radius: 0.5, y: 0.5)
            }
        }
    }
}

/// Lines things up and goes on in the next line when there is no room left.
private struct FlowLayout: Layout {
    let spacing: Double

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width ?? .infinity).size
    }

    /// Every row is centred.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let origins = arrange(subviews, width: bounds.width).origins
        var rowWidths: [Double: Double] = [:]
        for (subview, origin) in zip(subviews, origins) {
            rowWidths[origin.y] = origin.x + subview.sizeThatFits(.unspecified).width
        }
        for (subview, origin) in zip(subviews, origins) {
            let indent = (bounds.width - (rowWidths[origin.y] ?? bounds.width)) / 2
            subview.place(
                at: CGPoint(x: bounds.minX + indent + origin.x, y: bounds.minY + origin.y), proposal: .unspecified
            )
        }
    }

    private func arrange(_ subviews: Subviews, width: Double) -> (origins: [CGPoint], size: CGSize) {
        var origins: [CGPoint] = []
        var next = CGPoint.zero
        var size = CGSize.zero
        for subview in subviews {
            let needed = subview.sizeThatFits(.unspecified)
            if next.x > 0, next.x + needed.width > width { next = CGPoint(x: 0, y: size.height + spacing) }
            origins.append(next)
            size.width = max(size.width, next.x + needed.width)
            size.height = max(size.height, next.y + needed.height)
            next.x += needed.width + spacing
        }
        return (origins, size)
    }
}
