import Foundation
import Testing
@testable import PadglideCore

struct ConfigTests {
    private let directory = FileManager.default.temporaryDirectory
        .appending(path: "padglide-tests-\(UUID().uuidString)", directoryHint: .isDirectory)

    private var store: ConfigStore { ConfigStore(directory: directory) }

    private func write(_ text: String) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: store.fileURL)
    }

    private func fileNames() -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false))) ?? []
    }

    private func cleanUp() {
        try? FileManager.default.removeItem(at: directory)
    }

    /// A configuration with one layer that uses every kind of parameter.
    private var sample: Config {
        let copy = ActionRef(id: ActionID(rawValue: "copy"), parameter: .none)
        let shortcut = ActionRef(
            id: ActionID(rawValue: "customShortcut"),
            parameter: .keyCombo(KeyCombo(keyCode: 12, modifiers: [.command, .option]))
        )
        let parameters: [ActionParameter] = [
            .none, .screenshot(.selection), .path("/Applications"), .link("https://example.com"),
            .text("Grüße"), .shortcutName("Focus"), .pair(forward: copy, backward: shortcut),
        ]
        var config = Config.standard
        config.isEnabled = false
        config.showsHUD = false
        config.hapticsEnabled = false
        config.edgeWidth = 0.22
        config.layers.append(Layer(
            modifiers: [.option, .control],
            top: parameters.map { Field(action: ActionRef(id: ActionID(rawValue: "x"), parameter: $0)) },
            bottom: [Field(action: shortcut, sensitivity: 2.5, isInverted: true)]
        ))
        return config
    }

    @Test func standardLayout() throws {
        #expect(Config.standard.layers.count == 1)
        let layer = try #require(Config.standard.layers.first)
        #expect(layer.top.map(\.action.id.rawValue) == ["previousTrack", "playPause", "nextTrack"])
        #expect(layer.left.map(\.action.id.rawValue) == ["brightness"])
        #expect(layer.right.map(\.action.id.rawValue) == ["volume"])
        #expect(layer.bottom.isEmpty)
        #expect(layer.modifiers == [.command])
        #expect(Config.standard.version == 1)
        #expect(Config.standard.isEnabled)
        #expect(Config.standard.showsHUD)
        #expect(Config.standard.hapticsEnabled)
        #expect(Config.standard.edgeWidth == 0.18)
    }

    @Test func standardActionsMatchTheirParameters() {
        for edge in Edge.allCases {
            for field in Config.standard.layers[0][edge] {
                #expect(ActionCatalog.parameterMatches(field.action))
            }
        }
    }

    @Test func thresholdValues() {
        let thresholds = Thresholds.standard
        #expect(thresholds.tapMaxDuration == 0.30)
        #expect(thresholds.tapMaxTravel == 0.03)
        #expect(thresholds.slideMinTravel == 0.03)
        #expect(thresholds.stepDistance == 0.08)
        #expect(thresholds.defaultEdgeWidth == 0.18)
        #expect(thresholds.edgeWidthRange == 0.10...0.30)
        #expect(thresholds.clickSwallowWindow == 0.35)
        #expect(thresholds.sensitivityRange == 0.25...4)
        #expect(thresholds.axisDominance == 1.5)
    }

    @Test func edgeLimits() {
        #expect(Edge.top.maxFields == 6 && Edge.bottom.maxFields == 6 && Edge.left.maxFields == 2 && Edge.right.maxFields == 2)
        #expect(Edge.allCases.filter(\.isHorizontal) == [.top, .bottom])
        #expect(Edge.allCases.map(\.titleKey) == ["edge.top", "edge.bottom", "edge.left", "edge.right"])
    }

    @Test func layerSubscriptReadsAndWritesEachEdge() {
        var layer = Layer(modifiers: [.command])
        for edge in Edge.allCases {
            #expect(layer[edge].isEmpty)
            layer[edge] = [Field(action: ActionRef(id: ActionID(rawValue: edge.rawValue), parameter: .none))]
        }
        #expect([layer.top, layer.bottom, layer.left, layer.right].map { $0.first?.action.id.rawValue }
            == ["top", "bottom", "left", "right"])
        #expect(layer[.left] == layer.left)
    }

    @Test func layerIsFoundByExactModifiers() {
        #expect(Config.standard.layer(for: [.command]) == Config.standard.layers[0])
        #expect(Config.standard.layer(for: [.command, .shift]) == nil)
        #expect(Config.standard.layer(for: []) == nil)
    }

    @Test func modifierSymbolsUseAppleOrder() {
        #expect(ModifierSet([.command, .shift]).symbols == "⇧⌘")
        #expect(ModifierSet([.command, .shift, .option, .control]).symbols == "⌃⌥⇧⌘")
        #expect(ModifierSet().symbols == "")
        #expect([ModifierSet.command, .option, .control, .shift].map(\.rawValue) == [1, 2, 4, 8])
    }

    @Test func fieldLookupFindsEdgeAndIndex() throws {
        let config = sample
        let wanted = config.layers[1].top[3]
        let found = try #require(config.field(wanted.id))
        #expect(found.layer == config.layers[1])
        #expect(found.edge == .top)
        #expect(found.index == 3)
        #expect(found.field == wanted)
        #expect(config.field(UUID()) == nil)
    }

    @Test func roundTripsThroughJSON() throws {
        defer { cleanUp() }
        let original = sample
        try store.save(original)
        let loaded = store.load()
        #expect(loaded.config == original)
        #expect(loaded.wasRecovered == false)
        #expect(fileNames() == ["config.json"])
    }

    @Test func savedFileIsReadableJSON() throws {
        defer { cleanUp() }
        try store.save(.standard)
        let text = try String(contentsOf: store.fileURL, encoding: .utf8)
        #expect(text.contains("\n  \"edgeWidth\""))
        #expect(text.contains("\"id\" : \"volume\""))
        let keys = ["\"edgeWidth\"", "\"hapticsEnabled\"", "\"isEnabled\"", "\n  \"layers\"", "\"showsHUD\"", "\n  \"version\""]
        let positions = keys.compactMap { text.range(of: $0)?.lowerBound }
        #expect(positions.count == keys.count)
        #expect(positions == positions.sorted())
    }

    @Test func missingFileGivesStandard() {
        defer { cleanUp() }
        let loaded = store.load()
        #expect(loaded.config == .standard)
        #expect(loaded.wasRecovered == false)
        #expect(!FileManager.default.fileExists(atPath: store.fileURL.path(percentEncoded: false)))
    }

    private func expectSetAside(_ content: String) throws {
        try write(content)
        let loaded = store.load()
        #expect(loaded.config == .standard)
        #expect(loaded.wasRecovered)
        let names = fileNames()
        #expect(names.count == 1)
        let name = try #require(names.first)
        #expect(name.hasPrefix("config.corrupt-") && name.hasSuffix(".json"))
        #expect(try String(contentsOf: directory.appending(path: name), encoding: .utf8) == content)
    }

    @Test func corruptFileIsSetAside() throws {
        defer { cleanUp() }
        try expectSetAside("{nope")
    }

    private func newerFile() throws -> String {
        var config = Config.standard
        config.version = 99
        return String(decoding: try JSONEncoder().encode(config), as: UTF8.self)
    }

    @Test func newerVersionIsSetAside() throws {
        defer { cleanUp() }
        try expectSetAside(newerFile())
    }

    @Test func secondCorruptFileDoesNotOverwriteTheFirst() throws {
        defer { cleanUp() }
        for content in ["{one", "{two"] {
            try write(content)
            #expect(store.load().wasRecovered)
        }
        #expect(fileNames().filter { $0.hasPrefix("config.corrupt-") }.count == 2)
    }

    private var outOfRange: Config {
        var config = Config.standard
        config.edgeWidth = 0.9
        config.layers[0].right[0].sensitivity = 9
        config.layers[0].left[0].sensitivity = 0.01
        return config
    }

    @Test func sensitivityAndEdgeWidthAreClampedOnLoad() throws {
        defer { cleanUp() }
        try store.save(outOfRange)
        let loaded = store.load()
        #expect(loaded.wasRecovered == false)
        #expect(loaded.config.edgeWidth == 0.30)
        #expect(loaded.config.layers[0].right[0].sensitivity == 4)
        #expect(loaded.config.layers[0].left[0].sensitivity == 0.25)
    }

    @Test func exportedFileCanBeImported() throws {
        defer { cleanUp() }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: "export.json")
        let original = sample
        try store.export(original, to: url)
        #expect(try store.importConfig(from: url) == original)
        #expect(fileNames() == ["export.json"])
    }

    @Test func importClampsValues() throws {
        defer { cleanUp() }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: "export.json")
        try store.export(outOfRange, to: url)
        let imported = try store.importConfig(from: url)
        #expect(imported.edgeWidth == 0.30)
        #expect(imported.layers[0].right[0].sensitivity == 4)
    }

    @Test func importRejectsBadFilesWithoutTouchingThem() throws {
        defer { cleanUp() }
        // Cut off, from a newer version, and JSON that is something else.
        for content in ["{nope", try newerFile(), "[]", "{\"name\": \"x\"}", "{\"version\": 1}"] {
            try write(content)
            #expect(throws: (any Error).self) { try store.importConfig(from: store.fileURL) }
            #expect(fileNames() == ["config.json"])
            #expect(try String(contentsOf: store.fileURL, encoding: .utf8) == content)
        }
        #expect(throws: (any Error).self) { try store.importConfig(from: directory.appending(path: "missing.json")) }
    }

    /// What the interface reports after an import: seven fields at the top, an unknown action, a layer twice.
    @Test func importedSurplusIsCounted() throws {
        defer { cleanUp() }
        func field(_ id: String) -> Field { Field(action: ActionRef(id: ActionID(rawValue: id), parameter: .none)) }
        var config = Config.standard
        config.layers[0].top = (1...7).map { _ in field("copy") }
        config.layers[0].bottom = [field("teleport"), field("paste")]
        config.layers.append(Layer(modifiers: [.command]))
        try store.save(config)
        let result = try store.importConfig(from: store.fileURL).sanitized()
        #expect(result.removedFields == 2)
        #expect(result.removedLayers == 1)
        #expect(result.config.layers.count == 1)
        #expect(result.config.layers[0].top.count == 6)
        #expect(result.config.layers[0].bottom.map(\.action.id.rawValue) == ["paste"])
    }

    /// Without a layer there is nothing to import. The standard setup in its place would replace the user's layout.
    @Test func importRejectsAFileWithoutAUsableLayer() throws {
        defer { cleanUp() }
        for layers in [[], [Layer(modifiers: [])]] {
            var config = Config.standard
            config.layers = layers
            try store.save(config)
            #expect(throws: (any Error).self) { try store.importConfig(from: store.fileURL) }
            // The app's own file still loads.
            let loaded = store.load()
            #expect(!loaded.wasRecovered)
            #expect(loaded.config.sanitized().config.layers == Config.standard.layers)
        }
    }

    // MARK: Copy before something gets lost

    private func copies() -> [String] { fileNames().filter { $0.hasPrefix("config.corrupt-") } }

    private func configWithUnknownAction() -> Config {
        var config = Config.standard
        config.layers[0].bottom = [Field(action: ActionRef(id: ActionID(rawValue: "teleport"), parameter: .none))]
        return config
    }

    @Test func fileThatWillLoseSomethingIsCopiedOnceBeforeItIsWritten() throws {
        defer { cleanUp() }
        try store.save(configWithUnknownAction())
        let original = try Data(contentsOf: store.fileURL)

        let store = store
        let cleaned = store.load().config.sanitized().config
        #expect(copies().isEmpty)
        try store.save(cleaned)
        #expect(copies().count == 1)
        let copy = try #require(copies().first)
        #expect(copy.hasSuffix(".json"))
        #expect(try Data(contentsOf: directory.appending(path: copy)) == original)
        #expect(store.load().config == cleaned)

        try store.save(.standard)
        #expect(copies().count == 1)
    }

    @Test func aDroppedLayerIsReasonEnoughForACopy() throws {
        defer { cleanUp() }
        var config = Config.standard
        config.layers.append(Layer(modifiers: [.command]))
        try store.save(config)
        let store = store
        try store.save(store.load().config.sanitized().config)
        #expect(copies().count == 1)
    }

    @Test func usableFileIsNotCopied() throws {
        defer { cleanUp() }
        try store.save(.standard)
        let store = store
        _ = store.load()
        try store.save(outOfRange)
        #expect(fileNames() == ["config.json"])
    }

    @Test func missingFileNeedsNoCopy() throws {
        defer { cleanUp() }
        try store.save(configWithUnknownAction())
        let store = store
        _ = store.load()
        try FileManager.default.removeItem(at: store.fileURL)
        try store.save(.standard)
        #expect(fileNames() == ["config.json"])
    }

    @Test func exportNameCarriesTheLocalDate() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
        let lateEvening = Date(timeIntervalSince1970: 1_767_222_000) // 2025-12-31 23:00 UTC
        #expect(ConfigStore.exportFileName(on: lateEvening, timeZone: utc) == "Padglide-2025-12-31.json")
        #expect(ConfigStore.exportFileName(on: lateEvening, timeZone: tokyo) == "Padglide-2026-01-01.json")
    }

    @Test func unknownActionIDStillDecodes() throws {
        defer { cleanUp() }
        var config = Config.standard
        config.layers[0].bottom = [Field(action: ActionRef(id: ActionID(rawValue: "teleport"), parameter: .none))]
        try store.save(config)
        let loaded = store.load()
        #expect(loaded.wasRecovered == false)
        #expect(loaded.config == config)
    }
}
