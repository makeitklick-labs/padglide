import AppKit
import Testing
@testable import PadglideCore

struct ActionCatalogTests {
    private func ref(_ id: String, _ parameter: ActionParameter = .none) -> ActionRef {
        ActionRef(id: ActionID(rawValue: id), parameter: parameter)
    }

    private func ids(in group: ActionGroup) -> [String] {
        ActionCatalog.all.filter { $0.group == group }.map(\.id.rawValue)
    }

    @Test func hasFortyFourActions() {
        #expect(ActionCatalog.all.count == 44)
        #expect(ActionCatalog.all.filter { $0.kind == .key }.count == 33)
        #expect(ActionCatalog.all.filter { $0.kind != .key }.count == 11)
    }

    @Test func idsAreUnique() {
        #expect(Set(ActionCatalog.all.map(\.id)).count == ActionCatalog.all.count)
    }

    @Test func groupCounts() {
        let expected: [ActionGroup: Int] = [
            .slider: 11, .music: 4, .screen: 3, .mac: 4, .edit: 6, .tabsAndWindows: 9, .open: 4, .other: 3,
        ]
        for group in ActionGroup.allCases {
            #expect(ids(in: group).count == expected[group], "\(group)")
        }
    }

    @Test func groupsHoldTheirActions() {
        #expect(ids(in: .slider) == [
            "volume", "brightness", "keyboardBrightness", "scroll", "trackPosition",
            "zoom", "switchApps", "switchTabs", "switchDesktops", "undoRedo", "customPair",
        ])
        #expect(ids(in: .music) == ["playPause", "nextTrack", "previousTrack", "mute"])
        #expect(ids(in: .screen) == ["displaySleep", "lockScreen", "screenshot"])
        #expect(ids(in: .mac) == ["missionControl", "appWindows", "showDesktop", "spotlight"])
        #expect(ids(in: .edit) == ["copy", "paste", "cut", "undo", "redo", "selectAll"])
        #expect(ids(in: .tabsAndWindows) == [
            "newTab", "closeTab", "nextTab", "back", "forward", "reload", "minimize", "fullscreen", "lastApp",
        ])
        #expect(ids(in: .open) == ["openApp", "openFile", "openFolder", "openLink"])
        #expect(ids(in: .other) == ["customShortcut", "typeText", "runShortcut"])
    }

    @Test func sliderStyles() {
        let continuous = ActionCatalog.all.filter { $0.kind == .slider(.continuous) }.map(\.id.rawValue)
        let stepped = ActionCatalog.all.filter { $0.kind == .slider(.stepped) }.map(\.id.rawValue)
        #expect(continuous == ["volume", "brightness", "keyboardBrightness", "scroll", "trackPosition"])
        #expect(stepped == ["zoom", "switchApps", "switchTabs", "switchDesktops", "undoRedo", "customPair"])
    }

    @Test func titleKeysFollowTheIdentifiers() {
        for descriptor in ActionCatalog.all {
            #expect(descriptor.titleKey == "action.\(descriptor.id.rawValue)")
        }
        #expect(ActionGroup.tabsAndWindows.titleKey == "group.tabsAndWindows")
    }

    @Test func everySymbolExists() {
        for descriptor in ActionCatalog.all {
            #expect(NSImage(systemSymbolName: descriptor.symbol, accessibilityDescription: nil) != nil, "\(descriptor.symbol)")
        }
    }

    @Test func descriptorLookup() {
        #expect(ActionCatalog.descriptor(ActionID(rawValue: "volume"))?.group == .slider)
        #expect(ActionCatalog.descriptor(ActionID(rawValue: "teleport")) == nil)
    }

    @Test func parameterMatchesRejectsWrongKind() {
        #expect(!ActionCatalog.parameterMatches(ref("openLink")))
        #expect(!ActionCatalog.parameterMatches(ref("openApp", .link("https://example.com"))))
        #expect(!ActionCatalog.parameterMatches(ref("copy", .text("x"))))
        #expect(!ActionCatalog.parameterMatches(ref("teleport")))
    }

    @Test func parameterMatchesAcceptsTheRightKind() {
        let matching: [ActionRef] = [
            ref("copy"), ref("volume"), ref("screenshot", .screenshot(.toolbar)),
            ref("openApp", .path("/a")), ref("openFile", .path("/a")), ref("openFolder", .path("/a")),
            ref("openLink", .link("https://example.com")),
            ref("customShortcut", .keyCombo(KeyCombo(keyCode: 0, modifiers: [.command]))),
            ref("typeText", .text("x")), ref("runShortcut", .shortcutName("x")),
            ref("customPair", .pair(forward: ref("copy"), backward: ref("openApp", .path("/a")))),
        ]
        for action in matching {
            #expect(ActionCatalog.parameterMatches(action), "\(action.id.rawValue)")
        }
    }

    @Test func pairNeedsTwoCompleteKeyActions() {
        let copy = ref("copy")
        let innerPair = ref("customPair", .pair(forward: copy, backward: copy))
        for wrong in [ref("volume"), ref("openLink"), ref("teleport"), innerPair] {
            #expect(!ActionCatalog.parameterMatches(ref("customPair", .pair(forward: wrong, backward: copy))))
            #expect(!ActionCatalog.parameterMatches(ref("customPair", .pair(forward: copy, backward: wrong))))
        }
        #expect(!ActionCatalog.parameterMatches(ref("customPair")))
    }
}
