import Testing
@testable import PadglideActions

/// Only what is turned down. Everything else would really happen.
@MainActor
struct SystemCommandsTests {
    private let commands = SystemCommands()

    @Test func missingPathIsNotOpened() {
        #expect(!commands.open(path: "/Applications/No Such App.app"))
        #expect(!commands.open(path: ""))
    }

    @Test(arguments: ["", "www.example.com", "just text"])
    func linkWithoutSchemeIsNotOpened(link: String) {
        #expect(!commands.open(link: link))
    }
}
