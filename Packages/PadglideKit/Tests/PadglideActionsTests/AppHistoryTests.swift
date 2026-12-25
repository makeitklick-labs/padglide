import Testing
@testable import PadglideActions

struct AppHistoryTests {
    private func history(_ activations: [String]) -> RecentApps<String> {
        activations.reduce(into: RecentApps()) { $0.activated($1) { _ in true } }
    }

    @Test func nothingBeforeTheFirstApp() {
        #expect(history([]).previous { _ in true } == nil)
        #expect(history(["Mail", "Mail"]).previous { _ in true } == nil)
    }

    @Test func previousIsTheOneBeforeTheCurrent() {
        #expect(history(["Mail", "Safari", "Notes"]).previous { _ in true } == "Safari")
        #expect(history(["Mail", "Safari", "Mail"]).previous { _ in true } == "Safari")
    }

    @Test func skipsAppsThatHaveQuit() {
        #expect(history(["Mail", "Safari", "Notes"]).previous { $0 != "Safari" } == "Mail")
        #expect(history(["Safari", "Notes"]).previous { $0 != "Safari" } == nil)
    }
}
