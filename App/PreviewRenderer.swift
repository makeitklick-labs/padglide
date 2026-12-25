import AppKit
import PadglideActions
import PadglideCore
import SwiftUI

/// Writes pictures of the real views, so that they can be checked without anyone at the screen.
///
/// Runs instead of the app. The model is never started: nothing listens to fingers or keys, and no file besides the
/// pictures is read or written.
@MainActor
enum PreviewRenderer {
    @MainActor private struct Preview {
        let name: String
        let content: AnyView

        init(_ name: String, _ view: some View) {
            self.name = name
            // The app is not the active one while it renders. Prominent buttons would be grey otherwise.
            // Switches ask AppKit instead and stay grey.
            content = AnyView(view.environment(\.rendersPreview, true).environment(\.appearsActive, true))
        }

        init(_ name: String, popover state: GesturesState) {
            self.init(name, PopoverRoot(gestures: state))
        }
    }

    static func run(folder: URL) -> Never {
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApp.finishLaunching()
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                for preview in previews() {
                    let file = folder.appending(path: "\(preview.name)-\(name).png")
                    try picture(of: preview.content, appearance: NSAppearance(named: appearance)).write(to: file)
                }
            }
            exit(0)
        } catch {
            fputs("Rendering the previews failed: \(error)\n", stderr)
            exit(1)
        }
    }

    // MARK: States

    private static func previews() -> [Preview] {
        let isGerman = Bundle.main.preferredLocalizations.first == "de"
        return [
            Preview("standard", popover: state(.standard)),
            Preview("full", popover: full()),
            Preview("empty-layer", popover: emptyLayer()),
            Preview("live", popover: live()),
            Preview("permission-missing", popover: GesturesState(model: AppModel(isAccessibilityGranted: false))),
            Preview("paused", popover: paused()),
            Preview("more-menu", MoreMenu(model: AppModel(isAccessibilityGranted: true)) {}),
            Preview("layer-menu", LayerMenu(state: GesturesState(model: AppModel(isAccessibilityGranted: true))) {}),
            Preview(
                "layer-menu-delete",
                LayerMenu(state: GesturesState(model: AppModel(isAccessibilityGranted: true)), asksForDeletion: true) {}
            ),
            Preview("status-no-keys", popover: withoutInput(isListening: false, isReadingTrackpad: true)),
            Preview("status-no-trackpad", popover: withoutInput(isListening: true, isReadingTrackpad: false)),
            Preview("picker", popover: picker(search: "")),
            Preview("picker-search", popover: picker(search: isGerman ? "laut" : "vol")),
        ]
            + SettingsPane.allCases.map { Preview("settings-\($0.rawValue)", SettingsView(state: settings($0))) }
            + [
                Preview("settings-permission-missing", SettingsView(state: settings(.permissions, isGranted: false))),
                Preview("welcome-1", WelcomeView(state: welcome(.intro))),
                Preview("welcome-2", WelcomeView(state: welcome(.permission, isGranted: false))),
                Preview("welcome-2-granted", WelcomeView(state: welcome(.permission))),
                Preview("welcome-3", WelcomeView(state: welcome(.tryIt))),
                Preview("hud-level", HUDView(feedback: .level(symbol: "speaker.wave.2.fill", value: 0.62))),
                Preview("hud-label", HUDView(feedback: .label(symbol: "playpause.fill", titleKey: "action.playPause"))),
                Preview("inspector", InspectorView(state: inspector())),
            ]
    }

    private static func state(_ config: Config) -> GesturesState {
        let model = AppModel(isAccessibilityGranted: true)
        model.config = config
        return GesturesState(model: model)
    }

    private static func full() -> GesturesState {
        func fields(_ ids: String...) -> [Field] {
            ids.map { Field(action: ActionRef(id: ActionID(rawValue: $0), parameter: .none)) }
        }
        let layer = Layer(
            modifiers: .command,
            top: fields("previousTrack", "playPause", "nextTrack", "mute", "switchTabs", "missionControl"),
            bottom: fields("copy", "paste"),
            left: fields("brightness"),
            right: fields("volume", "scroll")
        )
        let state = state(Config(layers: [layer]))
        state.fieldID = layer.right[0].id
        return state
    }

    private static func paused() -> GesturesState {
        var config = Config.standard
        config.isEnabled = false
        return state(config)
    }

    private static func emptyLayer() -> GesturesState {
        let state = state(.standard)
        state.addLayer()
        return state
    }

    /// ⌘ is held and a finger slides up the volume.
    private static func live() -> GesturesState {
        let state = state(.standard)
        state.live.show(sliding(on: state.model), feedback: .level(symbol: "speaker.wave.2.fill", value: 0.71))
        return state
    }

    private static func sliding(on model: AppModel) -> LiveGesture {
        let volume = model.config.layers[0].right[0].id
        var gesture = LiveGesture()
        let activities: [EngineActivity] = [
            .input(.modifiers(.command)), .event(.began(volume)),
            .input(.frame(TouchFrame(time: 0, touches: [Touch(id: 1, x: 0.93, y: 0.6)]))),
        ]
        activities.forEach { gesture.note($0) }
        return gesture
    }

    private static func withoutInput(isListening: Bool, isReadingTrackpad: Bool) -> GesturesState {
        GesturesState(model: AppModel(
            isAccessibilityGranted: true, isListening: isListening, isReadingTrackpad: isReadingTrackpad
        ))
    }

    private static func picker(search: String) -> GesturesState {
        let state = state(.standard)
        state.openPicker(for: .top)
        state.picker?.selection.search = search
        return state
    }

    private static func settings(_ pane: SettingsPane, isGranted: Bool = true) -> SettingsState {
        let state = SettingsState(model: AppModel(isAccessibilityGranted: isGranted))
        state.pane = pane
        return state
    }

    private static func welcome(_ step: WelcomeState.Step, isGranted: Bool = true) -> WelcomeState {
        let state = WelcomeState(model: AppModel(isAccessibilityGranted: isGranted))
        state.step = step
        if step == .tryIt {
            state.live.show(sliding(on: state.model), feedback: .level(symbol: "speaker.wave.2.fill", value: 0.71))
            state.hasTried = true
        }
        return state
    }

    /// ⌘ is held, one finger slides over the volume and another one lies in the middle.
    private static func inspector() -> InspectorState {
        let model = AppModel(isAccessibilityGranted: true)
        let volume = model.config.layers[0].right[0].id
        let touches = [Touch(id: 1, x: 0.93, y: 0.55), Touch(id: 2, x: 0.4, y: 0.35)]
        let state = InspectorState(model: model)
        let activities: [EngineActivity] = [
            .input(.modifiers(.command)), .event(.armed), .event(.began(volume)), .event(.slide(volume, delta: 0.1)),
            .input(.frame(TouchFrame(time: 0, touches: touches))),
        ]
        activities.forEach { state.note($0, at: Date(timeIntervalSince1970: 1_798_200_000)) }
        return state
    }

    // MARK: Pictures

    private struct NoPicture: Error {}

    private static func picture(of view: AnyView, appearance: NSAppearance?) throws -> Data {
        let content = NSHostingView(
            rootView: view.background(Color(nsColor: .windowBackgroundColor))
        )
        let window = PreviewWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = appearance
        window.contentView = content
        window.setContentSize(content.fittingSize)
        // Only a window on the screen draws everything as usual, so it is there, but cannot be seen.
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }
        // Gives the views time to appear, to load and to lay themselves out.
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5))
        window.setContentSize(content.fittingSize)
        content.layoutSubtreeIfNeeded()

        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(content.bounds.width * 2), pixelsHigh: Int(content.bounds.height * 2),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { throw NoPicture() }
        bitmap.size = content.bounds.size
        content.cacheDisplay(in: content.bounds, to: bitmap)
        guard let data = bitmap.representation(using: .png, properties: [:]) else { throw NoPicture() }
        return data
    }
}

/// Counts as the window with the focus, which only the active app can have. Switches and sliders look at the app
/// all the same, so in the pictures they are grey where they would be coloured.
private final class PreviewWindow: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
    override var canBecomeKey: Bool { true }
}
