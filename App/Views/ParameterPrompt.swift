import AppKit
import PadglideCore
import SwiftUI
import UniformTypeIdentifiers

/// Asks for what an action needs to know. The field comes into being only with a usable answer.
/// Apps, files and folders are chosen in the system's dialog instead, see `PathDialog`.
struct ParameterPrompt: View {
    let descriptor: ActionDescriptor
    let state: GesturesState

    @State private var text = ""
    @State private var combo: KeyCombo?
    @State private var screenshotMode = ScreenshotMode.toolbar
    @FocusState private var isTyping: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch descriptor.parameter {
            case .link:
                // A plain string: as a key, the address would be drawn as a link and look like input.
                textField("https://example.com", lines: 1...1)
                explanation("A link with its beginning, such as https:// or mailto:")
            case .text:
                textField(String(localized: "Text"), lines: 4...8)
                explanation("The text is typed wherever the cursor is.")
            case .keyCombo:
                ShortcutRecorder(combo: $combo, model: state.model)
                explanation("Together with at least one of the keys ⌃ ⌥ ⇧ ⌘")
            case .screenshot:
                screenshotModes
            case .shortcutName:
                ShortcutNameList(model: state.model) { finish(.shortcutName($0)) }
            case .none, .application, .file, .folder, .pair:
                EmptyView()
            }
            if descriptor.parameter != .shortcutName {
                HStack {
                    Spacer()
                    Button("Use") { if let answer { finish(answer) } }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                        .disabled(answer == nil)
                }
            }
        }
        .onAppear { isTyping = true }
    }

    /// `nil` as long as what was entered cannot be used.
    private var answer: ActionParameter? {
        switch descriptor.parameter {
        case .link: .typedLink(text)
        case .text: text.isEmpty ? nil : .text(text)
        case .keyCombo: combo.map { .keyCombo($0) }
        case .screenshot: .screenshot(screenshotMode)
        case .none, .application, .file, .folder, .shortcutName, .pair: nil
        }
    }

    private func finish(_ parameter: ActionParameter) {
        state.finish(ActionRef(id: descriptor.id, parameter: parameter))
    }

    private func textField(_ prompt: String, lines: ClosedRange<Int>) -> some View {
        TextField(prompt, text: $text, axis: lines.upperBound > 1 ? .vertical : .horizontal)
            .lineLimit(lines)
            .textFieldStyle(.plain)
            .focused($isTyping)
            .padding(10)
            .card()
    }

    private func explanation(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var screenshotModes: some View {
        Picker("Screenshots", selection: $screenshotMode) {
            choice("Whole screen", .fullScreen)
            choice("Selected area", .selection)
            choice("Toolbar with all options", .toolbar)
        }
        .pickerStyle(.radioGroup)
        .labelsHidden()
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func choice(_ title: LocalizedStringKey, _ mode: ScreenshotMode) -> some View {
        HStack(spacing: 8) {
            Text(title)
            Text(verbatim: mode.shortcut).foregroundStyle(.secondary)
        }
        .tag(mode)
    }
}

/// The user's shortcuts from the Shortcuts app. Listing them takes a moment.
private struct ShortcutNameList: View {
    let model: AppModel
    let onChoose: (String) -> Void
    @State private var names: [String]?

    var body: some View {
        Group {
            if let names, names.isEmpty {
                Text("There are no shortcuts in the Shortcuts app.").foregroundStyle(.secondary)
            } else if let names {
                List(names, id: \.self) { name in
                    Button { onChoose(name) } label: {
                        Text(verbatim: name)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .scrollContentBackground(.hidden)
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 340)
        .card()
        .task { names = await model.shortcutNames() }
    }
}

/// The system's dialogs for choosing an app, a file or a folder, and for the files of the layout.
/// All of them call back with `nil` if the user cancels.
@MainActor
enum PathDialog {
    static func open(for kind: ParameterKind, completion: @escaping (String?) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = kind != .folder
        panel.canChooseDirectories = kind == .folder
        if kind == .application {
            panel.allowedContentTypes = [.application]
            panel.directoryURL = URL(filePath: "/Applications", directoryHint: .isDirectory)
        }
        show(panel) { completion($0?.path(percentEncoded: false)) }
    }

    static func openJSON(completion: @escaping (URL?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        show(panel, completion: completion)
    }

    static func saveJSON(named name: String, completion: @escaping (URL?) -> Void) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = name
        show(panel, completion: completion)
    }

    private static func show(_ panel: NSSavePanel, completion: @escaping (URL?) -> Void) {
        // The popover lies above normal windows and would cover the dialog.
        panel.level = max(NSApp.keyWindow?.level ?? .normal, panel.level)
        panel.begin { response in
            completion(response == .OK ? panel.url : nil)
        }
        panel.makeKeyAndOrderFront(nil)
    }
}

extension ParameterKind {
    /// Chosen in the system's dialog.
    var isPath: Bool { [.application, .file, .folder].contains(self) }
}
