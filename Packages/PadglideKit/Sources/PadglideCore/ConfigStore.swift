import Foundation

enum ConfigError: Error {
    case newerVersion(Int)
    case noUsableLayer
}

/// Reads and writes the configuration as JSON.
public final class ConfigStore {
    private let directory: URL
    /// The file holds something that `Config.sanitized()` leaves out, and that is lost when it is written.
    private var needsCopy = false

    /// The file `load()` and `save(_:)` work on. It does not exist before the first save.
    public var fileURL: URL { directory.appending(path: "config.json", directoryHint: .notDirectory) }

    public init(directory: URL) {
        self.directory = directory
    }

    /// Returns the stored configuration, or the standard one if there is none.
    /// A file that cannot be used is renamed to `config.corrupt-<timestamp>.json`
    /// and reported through `wasRecovered`. A file from which `Config.sanitized()` drops something stays, and
    /// `save(_:)` copies it to such a name before it writes for the first time.
    public func load() -> (config: Config, wasRecovered: Bool) {
        needsCopy = false
        guard FileManager.default.fileExists(atPath: fileURL.path(percentEncoded: false)) else {
            return (.standard, false)
        }
        do {
            let config = try read(fileURL)
            let cleaned = config.sanitized()
            needsCopy = cleaned.removedFields > 0 || cleaned.removedLayers > 0
            return (config, false)
        } catch {
            setAside()
            return (.standard, true)
        }
    }

    public func save(_ config: Config) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if needsCopy, FileManager.default.fileExists(atPath: fileURL.path(percentEncoded: false)) {
            try FileManager.default.copyItem(at: fileURL, to: unusedCopyURL())
        }
        needsCopy = false
        try export(config, to: fileURL)
    }

    public func export(_ config: Config, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(config).write(to: url, options: .atomic)
    }

    /// The name suggested for an exported file, with the date as in 2026-12-25 whatever the user's calendar is.
    public static func exportFileName(on date: Date, timeZone: TimeZone = .current) -> String {
        let day = date.formatted(Date.ISO8601FormatStyle(timeZone: timeZone).year().month().day())
        return "\(AppInfo.name)-\(day).json"
    }

    /// Reads a configuration from another file. Nothing on disk changes.
    /// Throws if it has no layer that can be used: `Config.sanitized()` would put the standard ones in its place.
    public func importConfig(from url: URL) throws -> Config {
        let config = try read(url)
        guard config.sanitized().removedLayers < config.layers.count else { throw ConfigError.noUsableLayer }
        return config
    }

    private func read(_ url: URL) throws -> Config {
        struct Header: Decodable { let version: Int }

        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        // The version comes first: a newer format may not decode as `Config` at all.
        let version = try decoder.decode(Header.self, from: data).version
        guard version <= Config.currentVersion else { throw ConfigError.newerVersion(version) }
        return clamped(try decoder.decode(Config.self, from: data))
    }

    private func clamped(_ config: Config) -> Config {
        func clamp(_ value: Double, to range: ClosedRange<Double>) -> Double {
            min(max(value, range.lowerBound), range.upperBound)
        }
        var result = config
        result.edgeWidth = clamp(result.edgeWidth, to: Thresholds.standard.edgeWidthRange)
        for index in result.layers.indices {
            for edge in Edge.allCases {
                result.layers[index][edge] = result.layers[index][edge].map { field in
                    var field = field
                    field.sensitivity = clamp(field.sensitivity, to: Thresholds.standard.sensitivityRange)
                    return field
                }
            }
        }
        return result
    }

    private func setAside() {
        try? FileManager.default.moveItem(at: fileURL, to: unusedCopyURL())
    }

    private func unusedCopyURL() -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let stem = "config.corrupt-\(formatter.string(from: Date()))"
        var target = directory.appending(path: "\(stem).json")
        var attempt = 1
        // An earlier file set aside in the same second is kept.
        while FileManager.default.fileExists(atPath: target.path(percentEncoded: false)) {
            attempt += 1
            target = directory.appending(path: "\(stem)-\(attempt).json")
        }
        return target
    }
}
