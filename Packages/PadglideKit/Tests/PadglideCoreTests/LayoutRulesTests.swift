import Foundation
import Testing
@testable import PadglideCore

struct LayoutRulesTests {
    private func action(_ id: String, _ parameter: ActionParameter = .none) -> ActionRef {
        ActionRef(id: ActionID(rawValue: id), parameter: parameter)
    }

    private func field(_ id: String, _ parameter: ActionParameter = .none) -> Field {
        Field(action: action(id, parameter))
    }

    private func names(_ fields: [Field]) -> [String] {
        fields.map(\.action.id.rawValue)
    }

    private func layer(top: [String] = [], left: [String] = []) -> Layer {
        Layer(modifiers: [.command], top: top.map { field($0) }, left: left.map { field($0) })
    }

    private func config(_ layers: [Layer]) -> Config {
        var config = Config.standard
        config.layers = layers
        return config
    }

    /// Writes the configuration to a real file and reads it back the way the app does.
    private func loadedFromDisk(_ config: Config) throws -> Config {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "padglide-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ConfigStore(directory: directory)
        try store.save(config)
        let loaded = store.load()
        #expect(loaded.wasRecovered == false)
        return loaded.config
    }

    @Test func addAppendsAtTheEnd() throws {
        var layer = layer(top: ["playPause"])
        #expect(layer.canAdd(to: .top))
        let added = layer.add(action("mute"), to: .top)
        let id = try #require(added)
        #expect(names(layer.top) == ["playPause", "mute"])
        #expect(layer.top.last == Field(id: id, action: action("mute")))
    }

    @Test func seventhFieldOnTopIsRejected() {
        var layer = layer(top: Array(repeating: "mute", count: 6))
        let before = layer
        #expect(!layer.canAdd(to: .top))
        let added = layer.add(action("playPause"), to: .top)
        #expect(added == nil)
        #expect(layer.top.count == 6)
        #expect(layer == before)
    }

    @Test func thirdFieldOnLeftIsRejected() {
        var layer = layer(left: ["volume", "brightness"])
        #expect(!layer.canAdd(to: .left))
        let added = layer.add(action("scroll"), to: .left)
        #expect(added == nil)
        #expect(layer.left.count == 2)
    }

    @Test func removeClosesTheGap() {
        var layer = layer(top: ["copy", "paste", "cut"])
        layer.remove(layer.top[1].id)
        #expect(names(layer.top) == ["copy", "cut"])
        let before = layer
        layer.remove(UUID())
        #expect(layer == before)
    }

    @Test func locationFindsEdgeAndIndex() throws {
        let layer = layer(top: ["copy", "paste"], left: ["volume"])
        let found = try #require(layer.location(of: layer.top[1].id))
        #expect(found.edge == .top && found.index == 1)
        #expect(layer.location(of: layer.left[0].id)?.edge == .left)
        #expect(layer.location(of: UUID()) == nil)
    }

    @Test func moveWithinEdgeReorders() {
        var layer = layer(top: ["copy", "paste", "cut"])
        let moved = layer.move(layer.top[0].id, to: .top, at: 2)
        #expect(moved)
        #expect(names(layer.top) == ["paste", "cut", "copy"])
    }

    @Test func moveWithinFullEdgeIsAllowed() {
        var layer = layer(left: ["volume", "brightness"])
        let moved = layer.move(layer.left[1].id, to: .left, at: 0)
        #expect(moved)
        #expect(names(layer.left) == ["brightness", "volume"])
    }

    @Test func moveToOtherEdgeKeepsIDAndSettings() {
        var layer = layer(top: ["copy"], left: ["volume"])
        layer.left[0].sensitivity = 2.5
        layer.left[0].isInverted = true
        let original = layer.left[0]
        let moved = layer.move(original.id, to: .top, at: 0)
        #expect(moved)
        #expect(layer.left.isEmpty)
        #expect(layer.top.first == original)
        #expect(names(layer.top) == ["volume", "copy"])
    }

    @Test func moveToFullEdgeFailsAndChangesNothing() {
        var layer = layer(top: ["copy"], left: ["volume", "brightness"])
        let before = layer
        let moved = layer.move(layer.top[0].id, to: .left, at: 0)
        #expect(!moved)
        #expect(layer == before)
    }

    @Test func moveOfUnknownFieldFails() {
        var layer = layer(top: ["copy"])
        let before = layer
        let moved = layer.move(UUID(), to: .bottom, at: 0)
        #expect(!moved)
        #expect(layer == before)
    }

    @Test func moveIndexIsClamped() {
        var layer = layer(top: ["copy", "paste", "cut"])
        let toEnd = layer.move(layer.top[0].id, to: .top, at: 99)
        #expect(toEnd)
        #expect(names(layer.top) == ["paste", "cut", "copy"])
        let toStart = layer.move(layer.top[2].id, to: .top, at: -5)
        #expect(toStart)
        #expect(names(layer.top) == ["copy", "paste", "cut"])
    }

    @Test func replaceActionKeepsIDButResetsSensitivityWhenKindChanges() {
        var layer = layer(left: ["volume"])
        let id = layer.left[0].id
        layer.left[0].sensitivity = 2
        layer.left[0].isInverted = true

        // Another slider, even of the other style, keeps the settings.
        layer.replaceAction(of: id, with: action("zoom"))
        #expect(layer.left[0] == Field(id: id, action: action("zoom"), sensitivity: 2, isInverted: true))

        layer.replaceAction(of: id, with: action("mute"))
        #expect(layer.left[0] == Field(id: id, action: action("mute"), sensitivity: 1, isInverted: false))

        layer.left[0].sensitivity = 3
        layer.left[0].isInverted = true
        layer.replaceAction(of: id, with: action("volume"))
        #expect(layer.left[0] == Field(id: id, action: action("volume")))
    }

    @Test func emptyModifiersCannotBeALayer() {
        #expect(!config([]).canAddLayer(with: []))
    }

    @Test func duplicateModifiersCannotBeALayer() {
        #expect(!Config.standard.canAddLayer(with: [.command]))
        #expect(Config.standard.canAddLayer(with: [.command, .shift]))
        #expect(Config.standard.canAddLayer(with: [.option]))
    }

    @Test func sanitizedDropsOverflowFields() throws {
        let ids = ["copy", "paste", "cut", "undo", "redo", "mute", "newTab", "reload"]
        let loaded = try loadedFromDisk(config([layer(top: ids, left: ["volume", "brightness", "scroll"])]))
        #expect(loaded.layers[0].top.count == 8)
        let result = loaded.sanitized()
        #expect(names(result.config.layers[0].top) == Array(ids.prefix(6)))
        #expect(names(result.config.layers[0].left) == ["volume", "brightness"])
        #expect(result.removedFields == 3)
        #expect(result.removedLayers == 0)
    }

    @Test func sanitizedDropsUnknownAction() throws {
        let loaded = try loadedFromDisk(config([layer(top: ["copy", "teleport", "paste"])]))
        let result = loaded.sanitized()
        #expect(names(result.config.layers[0].top) == ["copy", "paste"])
        #expect(result.removedFields == 1)
        #expect(result.removedLayers == 0)
    }

    @Test func sanitizedDropsUnusableFieldsBeforeCountingTheLimit() {
        let result = config([layer(left: ["teleport", "volume", "brightness"])]).sanitized()
        #expect(names(result.config.layers[0].left) == ["volume", "brightness"])
        #expect(result.removedFields == 1)
    }

    @Test func sanitizedDropsParameterMismatch() {
        var layer = layer(top: ["copy", "openApp"])
        layer.bottom = [field("mute", .text("x")), field("typeText", .text("x"))]
        let result = config([layer]).sanitized()
        #expect(names(result.config.layers[0].top) == ["copy"])
        #expect(names(result.config.layers[0].bottom) == ["typeText"])
        #expect(result.removedFields == 2)
    }

    @Test func sanitizedDropsSecondLayerWithSameModifiers() {
        let first = layer(top: ["copy"])
        // Fields of a dropped layer do not count as removed fields.
        let second = layer(top: ["paste", "teleport"])
        let result = config([first, second]).sanitized()
        #expect(result.config.layers == [first])
        #expect(result.removedLayers == 1)
        #expect(result.removedFields == 0)
    }

    @Test func sanitizedDropsLayerWithoutModifiers() {
        let kept = layer(top: ["copy"])
        let result = config([Layer(modifiers: []), kept]).sanitized()
        #expect(result.config.layers == [kept])
        #expect(result.removedLayers == 1)
    }

    @Test func sanitizedPutsInStandardLayersWhenNoneIsLeft() {
        var original = config([Layer(modifiers: [], top: [field("copy")])])
        original.isEnabled = false
        original.edgeWidth = 0.22
        let result = original.sanitized()
        var expected = original
        expected.layers = Config.standard.layers
        #expect(result.config == expected)
        #expect(result.removedLayers == 1)
        #expect(result.removedFields == 0)
    }

    @Test func sanitizedLeavesValidConfigUntouched() {
        var original = Config.standard
        original.layers.append(Layer(
            modifiers: [.option],
            top: [field("openApp", .path("/Applications")), field("screenshot", .screenshot(.toolbar))],
            right: [field("customPair", .pair(forward: action("copy"), backward: action("paste")))]
        ))
        let result = original.sanitized()
        #expect(result.config == original)
        #expect(result.removedFields == 0)
        #expect(result.removedLayers == 0)
    }

    /// As in a file in which someone has copied a layer by hand. Identifiers have to be unique, because changes
    /// look for them.
    @Test func sanitizedGivesDuplicatesNewIdentifiers() {
        let original = layer(top: ["copy", "paste"], left: ["volume"])
        var copy = original
        copy.modifiers = .option
        copy.top.append(copy.top[0])
        let result = config([original, copy]).sanitized()
        let layers = result.config.layers
        #expect(layers[0] == original)
        #expect(Set(layers.map(\.id)).count == 2)
        let fields = layers.flatMap { layer in Edge.allCases.flatMap { layer[$0] } }
        #expect(fields.count == 7)
        #expect(Set(fields.map(\.id)).count == 7)
        #expect(names(layers[1].top) == ["copy", "paste", "copy"])
        // Nothing was left out, so there is nothing to report.
        #expect(result.removedFields == 0)
        #expect(result.removedLayers == 0)
        #expect(result.config.sanitized().config == result.config)
    }

    @Test func sanitizedRemovesUndefinedModifiers() {
        let undefined = ModifierSet(rawValue: 16)
        var repaired = layer(top: ["copy"])
        repaired.modifiers = [.option, undefined]
        let empty = Layer(modifiers: undefined)
        let result = config([repaired, empty, Layer(modifiers: .option)]).sanitized()
        #expect(result.config.layers.map(\.modifiers) == [.option])
        #expect(names(result.config.layers[0].top) == ["copy"])
        // The one without a modifier left, and the second one for the same modifier.
        #expect(result.removedLayers == 2)
    }

    // MARK: Import

    @Test func importTakesOnlyTheLayout() {
        var own = config([layer(top: ["copy"])])
        own.isEnabled = true
        own.showsHUD = false
        own.hapticsEnabled = true
        var imported = config([Layer(modifiers: .option, right: [field("volume")])])
        imported.isEnabled = false
        imported.showsHUD = true
        imported.hapticsEnabled = false
        imported.edgeWidth = 0.25

        var expected = own
        expected.layers = imported.layers
        expected.edgeWidth = 0.25
        #expect(own.takingLayout(of: imported) == expected)
    }

    @Test func newLayerTakesTheFirstFreeModifiers() {
        var config = config([Layer(modifiers: .command)])
        var taken: [ModifierSet] = []
        while let free = config.firstFreeModifiers {
            #expect(config.canAddLayer(with: free))
            taken.append(free)
            config.layers.append(Layer(modifiers: free))
        }
        #expect(taken.prefix(3) == [.option, .control, [.shift, .command]])
        // The rest in ascending order, until all 15 combinations exist.
        #expect(taken.dropFirst(3).map(\.rawValue) == [3, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15])
        #expect(config.layers.count == 15)
    }

    // MARK: Chosen actions

    @Test func addAtTheStartPutsTheFieldBeforeTheOthers() throws {
        var layer = layer(top: ["playPause"])
        let added = layer.add(action("mute"), to: .top, atStart: true)
        #expect(added != nil)
        #expect(layer.top.map(\.id).first == added)
        #expect(layer.top.map(\.action.id.rawValue) == ["mute", "playPause"])
    }

    @Test func newFieldAtTheStartGoesBeforeTheOthers() throws {
        var config = Config.standard
        let layer = config.layers[0]
        let first = try #require(layer.top.first)
        let id = config.apply(action("copy"), to: .newField(layer: layer.id, edge: .top, atStart: true))
        #expect(config.layers[0].top.map(\.id).prefix(2) == [try #require(id), first.id])
    }

    @Test func newFieldGoesToTheLayerItWasChosenFor() throws {
        let chosen = Layer(modifiers: .command), other = Layer(modifiers: .option)
        var config = config([other, chosen])
        let applied = config.apply(action("mute"), to: .newField(layer: chosen.id, edge: .left))
        let id = try #require(applied)
        #expect(config.layers[0] == other)
        #expect(config.layers[1].left == [Field(id: id, action: action("mute"))])
    }

    @Test func replacementGoesToTheFieldItWasChosenFor() {
        let chosen = layer(top: ["playPause", "mute"]), other = Layer(modifiers: .option, top: [field("mute")])
        var config = config([other, chosen])
        let id = chosen.top[0].id
        let applied = config.apply(action("copy"), to: .field(id))
        #expect(applied == id)
        #expect(config.layers[0] == other)
        #expect(names(config.layers[1].top) == ["copy", "mute"])
    }

    @Test func actionWithoutItsPlaceChangesNothing() {
        let full = layer(left: ["mute", "mute"])
        var config = config([full])
        let before = config
        let goneLayer = config.apply(action("copy"), to: .newField(layer: UUID(), edge: .top))
        let goneField = config.apply(action("copy"), to: .field(UUID()))
        let fullEdge = config.apply(action("copy"), to: .newField(layer: full.id, edge: .left))
        #expect(goneLayer == nil)
        #expect(goneField == nil)
        #expect(fullEdge == nil)
        #expect(config == before)
    }
}
