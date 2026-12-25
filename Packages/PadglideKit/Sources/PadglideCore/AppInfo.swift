import Foundation

public enum AppInfo {
    public static let name = "Padglide"
    public static let bundleID = "de.pg-development.padglide"
    public static let repositoryURL = URL(string: "https://github.com/makeitklick-labs/padglide")!

    /// Where the app keeps its files. `PADGLIDE_SUPPORT_DIR` overrides the location.
    public static var supportDirectory: URL {
        supportDirectory(environment: ProcessInfo.processInfo.environment)
    }

    static func supportDirectory(environment: [String: String]) -> URL {
        if let override = environment["PADGLIDE_SUPPORT_DIR"], !override.isEmpty {
            return URL(filePath: override, directoryHint: .isDirectory)
        }
        return URL.applicationSupportDirectory.appending(path: name, directoryHint: .isDirectory)
    }
}
