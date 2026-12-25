import PadglideCore
import SwiftUI

/// What can be set for the selected field. Without one there is nothing here.
struct FieldDetail: View {
    let state: GesturesState

    var body: some View {
        if let (edge, index, field) = state.field {
            details(of: field, on: edge, index: index)
        }
    }

    private func details(of field: Field, on edge: PadEdge, index: Int) -> some View {
        let count = state.layer[edge].count
        return VStack(spacing: 0) {
            CardRow {
                SymbolBadge(symbol: field.action.symbol, tint: field.action.tint)
                VStack(alignment: .leading, spacing: 1) {
                    Text(field.action.title).fontWeight(.semibold)
                    if let summary = field.action.summary {
                        Text(verbatim: summary)
                            .font(.system(size: 12))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    field.placeText(on: edge, index: index, of: count)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .help(field.action.fullTitle)
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                moveButton("chevron.left", "Move towards the start", isEnabled: index > 0) {
                    state.move(field.id, to: edge, at: index - 1)
                }
                moveButton("chevron.right", "Move towards the end", isEnabled: index < count - 1) {
                    state.move(field.id, to: edge, at: index + 1)
                }
            }
            if field.action.isSlider {
                Divider()
                SliderRow(
                    title: "Sensitivity",
                    value: sensitivity(of: field),
                    range: Self.sensitivityRange,
                    valueText: Text("\(field.sensitivity, format: .number.precision(.fractionLength(0...1)))×")
                )
                Divider()
                SwitchRow(title: "Reverse direction", isOn: isInverted(field))
            }
            Divider()
            CardRow {
                Button("Other Action…") { state.openPicker(for: edge, replacing: field.id) }
                Spacer()
                // Shortcuts work without the focus. There is no text field here that would need these keys.
                Button("Remove", role: .destructive, action: state.removeSelectedField)
                    .keyboardShortcut(Self.backspace, modifiers: [])
                    .background {
                        Button("Remove", action: state.removeSelectedField)
                            .keyboardShortcut(.deleteForward, modifiers: [])
                            .opacity(0)
                            .accessibilityHidden(true)
                    }
            }
            .controlSize(.small)
        }
        .font(.system(size: 13))
        .card()
    }

    /// What the key sends. `KeyEquivalent.delete` is another character, which SwiftUI does not match with it.
    private static let backspace = KeyEquivalent("\u{7F}")

    private func moveButton(
        _ symbol: String, _ label: LocalizedStringKey, isEnabled: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .controlSize(.small)
        .disabled(!isEnabled)
        .help(Text(label))
        .accessibilityLabel(Text(label))
    }

    // MARK: Slider settings

    /// The slider runs over the doublings, so that the normal value 1 lies in its middle.
    private static let sensitivityRange: ClosedRange<Double> = {
        let range = Thresholds.standard.sensitivityRange
        return log2(range.lowerBound)...log2(range.upperBound)
    }()

    private func sensitivity(of field: Field) -> Binding<Double> {
        Binding(
            get: { log2(field.sensitivity) },
            // Snaps in the middle, because the exact 1 would be hard to hit again.
            set: { value in state.adjustSelectedField { $0.sensitivity = abs(value) < 0.1 ? 1 : exp2(value) } }
        )
    }

    private func isInverted(_ field: Field) -> Binding<Bool> {
        Binding(get: { field.isInverted }, set: { value in state.adjustSelectedField { $0.isInverted = value } })
    }
}
