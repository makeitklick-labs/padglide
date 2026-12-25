import AppKit
import PadglideActions
import PadglideCore
import SwiftUI

/// The list of actions that takes the place of everything else while the user chooses one.
struct ActionPicker: View {
    let state: GesturesState

    var body: some View {
        if let picker = state.picker {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Button(action: state.goBack) {
                        Label("Back", systemImage: "chevron.left").labelStyle(.iconOnly)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.circle)
                    .help(Text("Back"))
                    title(of: picker)
                        .font(.system(size: 15, weight: .semibold))
                    Spacer()
                }
                if let descriptor = picker.selection.step.asksFor.flatMap(ActionCatalog.descriptor) {
                    ParameterPrompt(descriptor: descriptor, state: state)
                        .transition(.opacity)
                } else {
                    // A new list for every step, so that the search field gets the focus again.
                    ActionList(state: state, picker: picker)
                        .id(picker.selection.step.half)
                        .transition(.opacity)
                }
            }
            // As large as the fields that it stands in for, whatever the step shows.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            // While a file dialog is open, only that counts.
            .disabled(isDialogOpen(picker))
        }
    }

    private func isDialogOpen(_ picker: GesturesState.Picker) -> Bool {
        state.model.keepsPopoverOpen && picker.selection.step.asksFor == nil
    }

    private func title(of picker: GesturesState.Picker) -> Text {
        let step = picker.selection.step
        if let descriptor = step.asksFor.flatMap(ActionCatalog.descriptor) { return Text(descriptor.title) }
        // Forward is up or to the right.
        return switch (step.half, picker.edge.isHorizontal) {
        case (nil, _): Text(LocalizedStringKey(picker.edge.titleKey))
        case (.forward, true): Text("Slide to the right")
        case (.forward, false): Text("Slide up")
        case (.backward, true): Text("Slide to the left")
        case (.backward, false): Text("Slide down")
        }
    }
}

private struct ActionList: View {
    let state: GesturesState
    let picker: GesturesState.Picker
    @FocusState private var isSearching: Bool

    var body: some View {
        let sections = ActionCatalog.sections(
            of: picker.actions.filter(picker.selection.offers), matching: picker.selection.search, title: \.title
        )
        let firstHit = picker.selection.search.isEmpty ? nil : sections.first?.actions.first

        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search actions", text: search)
                    .textFieldStyle(.plain)
                    .focused($isSearching)
                    .onSubmit { if let firstHit { state.choose(firstHit) } }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Color.tile, in: Capsule())

            ScrollView {
                LazyVStack(spacing: 1) {
                    ForEach(sections, id: \.group) { group, actions in
                        Section {
                            ForEach(actions, id: \.id) { descriptor in
                                ActionRow(descriptor: descriptor, isFirstHit: descriptor.id == firstHit?.id) {
                                    state.choose(descriptor)
                                }
                            }
                        } header: {
                            header(group)
                        }
                    }
                }
                if sections.isEmpty {
                    Text("Nothing found.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .padding(14)
                }
            }
            // Takes the room that is left, so that the popover stays calm while the user types.
            .frame(maxHeight: .infinity)
            .contentMargins(6, for: .scrollContent)
            .card()
            .clipShape(RoundedRectangle(cornerRadius: Design.cardRadius, style: .continuous))
        }
        .onAppear { isSearching = true }
    }

    private var search: Binding<String> {
        Binding(get: { state.picker?.selection.search ?? "" }, set: { state.picker?.selection.search = $0 })
    }

    private func header(_ group: ActionGroup) -> some View {
        Text(LocalizedStringKey(group.titleKey))
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.top, 8)
            .padding(.bottom, 3)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct ActionRow: View {
    let descriptor: ActionDescriptor
    /// The one that the return key takes.
    let isFirstHit: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                SymbolBadge(symbol: descriptor.symbol, tint: descriptor.group.tint, size: 22)
                Text(descriptor.parameter == .none ? descriptor.title : String(localized: "\(descriptor.title)…"))
                Spacer()
                Text(descriptor.kind.gesture)
                    .font(.system(size: 11))
                    .opacity(0.6)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .foregroundStyle(isHovered ? .white : .primary)
            .background(
                Color.accentColor.opacity(isHovered ? 1 : isFirstHit ? 0.18 : 0),
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

// MARK: - Actions in words

extension ActionDescriptor {
    var title: String { String(localized: String.LocalizationValue(titleKey)) }
}

extension ActionKind {
    var gesture: LocalizedStringKey { self == .key ? "tap" : "slide" }
}

extension ActionRef {
    private var descriptor: ActionDescriptor? { ActionCatalog.descriptor(id) }

    var symbol: String { descriptor?.symbol ?? "questionmark" }
    var tint: Color { descriptor?.group.tint ?? .gray }
    var title: String { descriptor?.title ?? id.rawValue }
    var isSlider: Bool { descriptor.map { $0.kind != .key } ?? false }

    /// What distinguishes fields with the same action: the app, the link, the shortcut.
    var summary: String? {
        switch parameter {
        case .none: nil
        case let .screenshot(mode): mode.shortcut
        case let .path(path): FileManager.default.displayName(atPath: path)
        case let .link(text), let .text(text), let .shortcutName(text): text
        case let .keyCombo(combo): combo.name
        case let .pair(forward, backward): "\(forward.shortName) / \(backward.shortName)"
        }
    }

    var fullTitle: String { [title, summary].compactMap { $0 }.joined(separator: ": ") }

    private var shortName: String { summary ?? title }
}

extension ScreenshotMode {
    var shortcut: String {
        switch self {
        case .fullScreen: "⇧⌘3"
        case .selection: "⇧⌘4"
        case .toolbar: "⇧⌘5"
        }
    }
}

extension KeyCombo {
    /// As the active keyboard layout labels the key.
    var name: String {
        let key = keyCode == 49 ? String(localized: "Space") : KeyCodeResolver.current().name(of: keyCode)
        return modifiers.symbols + key
    }
}

extension Field {
    /// "Right edge · Field 1 of 2 · slide"
    func placeText(on edge: PadEdge, index: Int, of count: Int) -> Text {
        let edge = String(localized: String.LocalizationValue(edge.titleKey))
        let gesture = action.isSlider ? String(localized: "slide") : String(localized: "tap")
        return Text("\(edge) · Field \(index + 1) of \(count) · \(gesture)")
    }
}
