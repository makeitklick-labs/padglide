import PadglideCore
import Testing
@testable import PadglideActions

private func ref(_ id: String, _ parameter: ActionParameter = .none) -> ActionRef {
    ActionRef(id: ActionID(rawValue: id), parameter: parameter)
}

/// A parameter that fits what the action asks for.
private func sampleParameter(_ kind: ParameterKind) -> ActionParameter {
    switch kind {
    case .none: .none
    case .screenshot: .screenshot(.selection)
    case .application: .path("/Applications/Safari.app")
    case .file: .path("/tmp/a.txt")
    case .folder: .path("/tmp")
    case .link: .link("https://example.com")
    case .keyCombo: .keyCombo(KeyCombo(keyCode: 12, modifiers: [.command, .option]))
    case .text: .text("hello")
    case .shortcutName: .shortcutName("Morning")
    case .pair: .pair(forward: ref("copy"), backward: ref("paste"))
    }
}

private func unavailable(_ id: String, _ reason: UnavailableReason) -> ActionFeedback {
    .unavailable(symbol: ActionCatalog.descriptor(ActionID(rawValue: id))!.symbol, reasonKey: reason.key)
}

private func perform(_ action: ActionRef, on fakes: FakePorts) -> ActionFeedback {
    ActionRunner(ports: fakes.ports).perform(action)
}

@Test func everyKeyActionHasAnExecutor() {
    let keys = ActionCatalog.all.filter { $0.kind == .key }
    #expect(keys.count == 33)
    for descriptor in keys {
        let fakes = FakePorts()
        let action = ActionRef(id: descriptor.id, parameter: sampleParameter(descriptor.parameter))
        let feedback = perform(action, on: fakes)
        #expect(!fakes.log.isEmpty, "\(descriptor.id.rawValue)")
        #expect(
            feedback == .label(symbol: descriptor.symbol, titleKey: descriptor.titleKey),
            "\(descriptor.id.rawValue)"
        )
    }
}

@Test(arguments: [
    ("playPause", "media playPause"), ("nextTrack", "media next"), ("previousTrack", "media previous"),
    ("mute", "mute true"),
    ("displaySleep", "sleepDisplay"), ("lockScreen", "press ⌃⌘q"),
    ("missionControl", "missionControl"),
    ("appWindows", "coreDock com.apple.expose.front.awake"),
    ("showDesktop", "coreDock com.apple.showdesktop.awake"),
    ("spotlight", "press ⌘#49"),
    ("copy", "press ⌘c"), ("paste", "press ⌘v"), ("cut", "press ⌘x"), ("undo", "press ⌘z"),
    ("redo", "press ⇧⌘z"), ("selectAll", "press ⌘a"),
    ("newTab", "press ⌘t"), ("closeTab", "press ⌘w"), ("nextTab", "press ⌃⇥"), ("back", "press ⌘["),
    ("forward", "press ⌘]"), ("reload", "press ⌘r"), ("minimize", "press ⌘m"), ("fullscreen", "press ⌃⌘f"),
    ("lastApp", "previousApp"),
])
func actionWithoutParameterTakesItsWay(id: String, line: String) {
    let fakes = FakePorts()
    _ = perform(ref(id), on: fakes)
    #expect(fakes.log == [line])
}

@Test(arguments: [
    ("openApp", ActionParameter.path("/Applications/Safari.app"), "open path /Applications/Safari.app"),
    ("openFile", .path("/tmp/a.txt"), "open path /tmp/a.txt"),
    ("openFolder", .path("/tmp"), "open path /tmp"),
    ("openLink", .link("https://example.com"), "open link https://example.com"),
    ("customShortcut", .keyCombo(KeyCombo(keyCode: 12, modifiers: [.command, .option])), "press ⌥⌘#12"),
    ("runShortcut", .shortcutName("Morning"), "runShortcut Morning"),
])
func actionWithParameterTakesItsWay(id: String, parameter: ActionParameter, line: String) {
    let fakes = FakePorts()
    _ = perform(ref(id, parameter), on: fakes)
    #expect(fakes.log == [line])
}

@Test func undoPressesCommandZ() {
    let fakes = FakePorts()
    _ = perform(ref("undo"), on: fakes)
    #expect(fakes.log == ["press ⌘z"])
}

@Test func nextTabPressesControlTab() {
    let fakes = FakePorts()
    _ = perform(ref("nextTab"), on: fakes)
    #expect(fakes.log == ["press ⌃⇥"])
}

@Test(arguments: [
    (ScreenshotMode.fullScreen, "press ⇧⌘3"),
    (.selection, "press ⇧⌘4"),
    (.toolbar, "press ⇧⌘5"),
])
func screenshotUsesMode(mode: ScreenshotMode, line: String) {
    let fakes = FakePorts()
    _ = perform(ref("screenshot", .screenshot(mode)), on: fakes)
    #expect(fakes.log == [line])
}

@Test func muteToggles() {
    let fakes = FakePorts()
    let runner = ActionRunner(ports: fakes.ports)
    _ = runner.perform(ref("mute"))
    _ = runner.perform(ref("mute"))
    #expect(fakes.log == ["mute true", "mute false"])
}

@Test func muteWithoutVolumeControlIsUnavailable() {
    let fakes = FakePorts()
    fakes.audio.isMuted = nil
    #expect(perform(ref("mute"), on: fakes) == unavailable("mute", .noVolumeControl))
    #expect(fakes.log.isEmpty)
}

@Test func spotlightDisabledInSystemSettingsIsUnavailable() {
    let fakes = FakePorts()
    fakes.system.hotKeys[64]?.isEnabled = false
    #expect(perform(ref("spotlight"), on: fakes) == unavailable("spotlight", .shortcutDisabled))
    #expect(fakes.log.isEmpty)
}

@Test func openAppWithMissingPathIsUnavailable() {
    let fakes = FakePorts()
    fakes.system.openPathWorks = false
    let feedback = perform(ref("openApp", .path("/Applications/Gone.app")), on: fakes)
    #expect(feedback == unavailable("openApp", .targetMissing))
    #expect(fakes.log == ["open path /Applications/Gone.app"])
}

@Test func refusedCommandIsUnavailable() {
    let fakes = FakePorts()
    fakes.audio.setMutedWorks = false
    fakes.system.sleepDisplayWorks = false
    fakes.system.openMissionControlWorks = false
    fakes.system.coreDockWorks = false
    fakes.system.activatePreviousAppWorks = false
    fakes.system.openLinkWorks = false
    fakes.system.runShortcutWorks = false
    #expect(perform(ref("mute"), on: fakes) == unavailable("mute", .noVolumeControl))
    for id in ["displaySleep", "missionControl", "appWindows", "showDesktop"] {
        #expect(perform(ref(id), on: fakes) == unavailable(id, .commandFailed), "\(id)")
    }
    #expect(perform(ref("lastApp"), on: fakes) == unavailable("lastApp", .targetMissing))
    let link = perform(ref("openLink", .link("no scheme")), on: fakes)
    #expect(link == unavailable("openLink", .invalidSetting))
    let shortcut = perform(ref("runShortcut", .shortcutName("Gone")), on: fakes)
    #expect(shortcut == unavailable("runShortcut", .targetMissing))
}

@Test func typeTextPassesTextThrough() {
    let fakes = FakePorts()
    _ = perform(ref("typeText", .text("Grüße 👋")), on: fakes)
    #expect(fakes.log == ["type Grüße 👋"])
}

@Test func wrongParameterTypeIsUnavailable() {
    let fakes = FakePorts()
    #expect(perform(ref("openApp", .text("Safari")), on: fakes) == unavailable("openApp", .invalidSetting))
    #expect(perform(ref("screenshot"), on: fakes) == unavailable("screenshot", .invalidSetting))
    #expect(perform(ref("copy", .text("x")), on: fakes) == unavailable("copy", .invalidSetting))
    #expect(fakes.log.isEmpty)
}

@Test func unknownActionIsUnavailable() {
    let fakes = FakePorts()
    let feedback = perform(ref("fromTheFuture"), on: fakes)
    #expect(feedback == .unavailable(symbol: "questionmark", reasonKey: UnavailableReason.invalidSetting.key))
    #expect(fakes.log.isEmpty)
}

@Test func keyActionReturnsLabelFeedback() {
    let fakes = FakePorts()
    #expect(perform(ref("copy"), on: fakes) == .label(symbol: "doc.on.doc", titleKey: "action.copy"))
}

@Test func performOnSliderActionDoesNothing() {
    let fakes = FakePorts()
    for descriptor in ActionCatalog.all where descriptor.kind != .key {
        let action = ActionRef(id: descriptor.id, parameter: sampleParameter(descriptor.parameter))
        #expect(perform(action, on: fakes) == ActionFeedback.none, "\(descriptor.id.rawValue)")
    }
    #expect(fakes.log.isEmpty)
}

@Test func onlyBrightnessWithoutHardwareIsNotOffered() {
    let fakes = FakePorts()
    #expect(ActionCatalog.all.allSatisfy { ActionCatalog.isAvailable($0.id, ports: fakes.ports) })

    fakes.brightness.display = nil
    fakes.brightness.keyboard = nil
    fakes.audio.volume = nil
    fakes.media.current = nil
    let hidden = ActionCatalog.all.filter { !ActionCatalog.isAvailable($0.id, ports: fakes.ports) }
    #expect(hidden.map(\.id.rawValue) == ["brightness", "keyboardBrightness"])
}

@Test func reasonKeysFollowTheCaseNames() {
    #expect(UnavailableReason.allCases.map(\.key) == UnavailableReason.allCases.map { "reason.\($0.rawValue)" })
    #expect(UnavailableReason.noVolumeControl.key == "reason.noVolumeControl")
}
