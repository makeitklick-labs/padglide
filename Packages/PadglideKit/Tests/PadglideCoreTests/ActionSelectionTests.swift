import Foundation
import Testing
@testable import PadglideCore

struct ActionSelectionTests {
    private func descriptor(_ id: String) throws -> ActionDescriptor {
        try #require(ActionCatalog.descriptor(ActionID(rawValue: id)))
    }

    private func ref(_ id: String, _ parameter: ActionParameter = .none) -> ActionRef {
        ActionRef(id: ActionID(rawValue: id), parameter: parameter)
    }

    // MARK: Search

    private let titles = [
        "volume": "Lautstärke", "playPause": "Play/Pause", "nextTrack": "Nächster Titel",
        "previousTrack": "Vorheriger Titel", "trackPosition": "Deine Stelle im Titel",
    ]

    private func search(_ text: String) -> [(group: ActionGroup, ids: [String])] {
        ActionCatalog.sections(of: ActionCatalog.all, matching: text) { titles[$0.id.rawValue] ?? "-" }
            .map { ($0.group, $0.actions.map(\.id.rawValue)) }
    }

    @Test func emptySearchKeepsAllGroupsInOrder() {
        for text in ["", "  "] {
            let sections = search(text)
            #expect(sections.map(\.group) == ActionGroup.allCases)
            #expect(sections.flatMap(\.ids).count == ActionCatalog.all.count)
        }
    }

    @Test(arguments: ["laut", "LAUT", " Laut ", "lautstarke"]) func searchIgnoresCaseSpacesAndAccents(text: String) {
        let sections = search(text)
        #expect(sections.map(\.group) == [.slider])
        #expect(sections.first?.ids == ["volume"])
    }

    @Test func searchLooksOnlyAtTheTitleAndDropsEmptyGroups() {
        let sections = search("titel")
        #expect(sections.map(\.group) == [.slider, .music])
        #expect(sections.map(\.ids) == [["trackPosition"], ["nextTrack", "previousTrack"]])
        #expect(search("volume").isEmpty)
    }

    // MARK: Choosing

    @Test func plainActionIsReadyAtOnce() throws {
        var selection = ActionSelection()
        let action = selection.choose(try descriptor("playPause"))
        #expect(action == ref("playPause"))
    }

    @Test func actionWithParameterIsReadyWithTheParameter() throws {
        var selection = ActionSelection()
        let early = selection.choose(try descriptor("openLink"))
        #expect(early == nil)
        #expect(selection.step.asksFor == ActionID(rawValue: "openLink"))
        let action = selection.finish(ref("openLink", .link("https://example.com")))
        #expect(action == ref("openLink", .link("https://example.com")))
    }

    @Test func wrongParameterIsNotTaken() throws {
        var selection = ActionSelection()
        _ = selection.choose(try descriptor("openLink"))
        let before = selection
        let action = selection.finish(ref("openLink", .text("x")))
        #expect(action == nil)
        #expect(selection == before)
    }

    @Test func pairAsksForBothHalves() throws {
        var selection = ActionSelection()
        #expect(selection.offers(try descriptor("volume")))
        _ = selection.choose(try descriptor("customPair"))
        #expect(selection.step.half == .forward)
        #expect(!selection.offers(try descriptor("volume")))
        #expect(!selection.offers(try descriptor("customPair")))
        #expect(selection.offers(try descriptor("typeText")))

        _ = selection.choose(try descriptor("typeText"))
        #expect(selection.step.half == .forward)
        let half = selection.finish(ref("typeText", .text("a")))
        #expect(half == nil)
        #expect(selection.step.half == .backward(after: ref("typeText", .text("a"))))
        #expect(selection.step.asksFor == nil)

        let action = selection.choose(try descriptor("mute"))
        #expect(action == ref("customPair", .pair(forward: ref("typeText", .text("a")), backward: ref("mute"))))
    }

    @Test func backGoesThroughTheStepsAndKeepsTheSearch() throws {
        var selection = ActionSelection()
        selection.search = "zwei"
        _ = selection.choose(try descriptor("customPair"))
        #expect(selection.search.isEmpty)
        _ = selection.choose(try descriptor("mute"))
        let toForwardHalf = selection.back()
        #expect(toForwardHalf)
        #expect(selection.step.half == .forward)
        let toStart = selection.back()
        #expect(toStart)
        #expect(selection.step.half == nil)
        #expect(selection.search == "zwei")
        let further = selection.back()
        #expect(!further)
    }

    @Test func secondHalfGoesBackToTheListOfTheFirst() throws {
        var selection = ActionSelection()
        _ = selection.choose(try descriptor("customPair"))
        _ = selection.choose(try descriptor("typeText"))
        _ = selection.finish(ref("typeText", .text("a")))
        let wentBack = selection.back()
        #expect(wentBack)
        #expect(selection.step.half == .forward)
        #expect(selection.step.asksFor == nil)
    }

    @Test func escapeLeavesAPromptForTheListAndKeepsItsSearch() throws {
        var selection = ActionSelection()
        selection.search = "link"
        _ = selection.choose(try descriptor("openLink"))
        let handled = selection.escape()
        #expect(handled)
        #expect(selection.step.asksFor == nil)
        #expect(selection.search == "link")
    }

    @Test func escapeClearsTheSearchBeforeItLeaves() throws {
        var selection = ActionSelection()
        _ = selection.choose(try descriptor("customPair"))
        _ = selection.choose(try descriptor("mute"))
        selection.search = "x"
        let cleared = selection.escape()
        #expect(cleared)
        #expect(selection.search.isEmpty)
        #expect(selection.step.half == .backward(after: ref("mute")))
        let toFirstHalf = selection.escape()
        #expect(toFirstHalf)
        #expect(selection.step.half == .forward)
        let toStart = selection.escape()
        #expect(toStart)
        #expect(selection.step.half == nil)
        let further = selection.escape()
        #expect(!further)
    }

    // MARK: Links

    @Test(arguments: [
        ("https://example.com", "https://example.com"), (" https://example.com/a?b=c \n", "https://example.com/a?b=c"),
        ("mailto:someone@example.com", "mailto:someone@example.com"), ("shortcuts://", "shortcuts://"),
        ("HTTP://localhost:3000", "HTTP://localhost:3000"), ("tel:12345", "tel:12345"),
        ("spotify:track:abc", "spotify:track:abc"), ("file:///Users", "file:///Users"),
        ("x-apple.systempreferences:com.apple.preference.security", "x-apple.systempreferences:com.apple.preference.security"),
    ]) func usableLink(text: String, link: String) {
        #expect(ActionParameter.typedLink(text) == .link(link))
    }

    @Test(arguments: ["", "  ", "example.com", "https:", "https://", "http:///a", "www.example.com/a",
        // What stands before the colon is a host here, and no app opens it.
        "localhost:3000", "example.com:8080/x", "localhost:3000//a", "https:example.com", "unknown:thing"])
    func unusableLink(text: String) {
        #expect(ActionParameter.typedLink(text) == nil)
    }
}
