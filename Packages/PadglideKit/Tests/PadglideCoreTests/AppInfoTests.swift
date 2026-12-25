import Foundation
import Testing
@testable import PadglideCore

struct AppInfoTests {
    @Test func nameIsPadglide() {
        #expect(AppInfo.name == "Padglide")
    }

    @Test func supportDirectoryDefaultsToApplicationSupport() {
        let expected = URL.applicationSupportDirectory.appending(path: AppInfo.name, directoryHint: .isDirectory)
        #expect(AppInfo.supportDirectory(environment: [:]) == expected)
        #expect(expected.path(percentEncoded: false).hasSuffix("/Library/Application Support/Padglide/"))
    }

    @Test func supportDirectoryFollowsEnvironmentOverride() {
        let url = AppInfo.supportDirectory(environment: ["PADGLIDE_SUPPORT_DIR": "/private/tmp/override"])
        #expect(url.path(percentEncoded: false) == "/private/tmp/override/")
    }

    @Test func emptyOverrideIsIgnored() {
        #expect(AppInfo.supportDirectory(environment: ["PADGLIDE_SUPPORT_DIR": ""])
            == AppInfo.supportDirectory(environment: [:]))
    }
}
