import Foundation
import PadglideActions
import PadglideCore
import Testing

/// Guards the app's string catalog. The catalog belongs to the app target, so it is read from the source tree.
struct LocalizationTests {
    private static let languages = ["en", "de"]

    private struct Catalog: Decodable {
        let strings: [String: Entry]
    }

    private struct Entry: Decodable {
        let extractionState: String?
        let localizations: [String: Localization]?
    }

    private struct Localization: Decodable {
        let stringUnit: Unit?
        /// By kind of variation, such as "plural", then by case, such as "one".
        let variations: [String: [String: Localization]]?
        let substitutions: [String: Localization]?

        var units: [Unit] {
            let nested = (variations?.values.flatMap(\.values) ?? []) + Array((substitutions ?? [:]).values)
            return (stringUnit.map { [$0] } ?? []) + nested.flatMap(\.units)
        }
    }

    private struct Unit: Decodable {
        let state: String
        let value: String
    }

    private static func catalog() throws -> Catalog {
        var root = URL(filePath: #filePath)
        // The file, its folder, "Tests", the package and "Packages".
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let file = root.appending(path: "App/Resources/Localizable.xcstrings")
        return try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: file))
    }

    @Test func everyCatalogKeyIsTranslated() throws {
        let strings = try Self.catalog().strings
        let edges = PadglideCore.Edge.allCases.map(\.titleKey)
        let keys = ActionCatalog.all.map(\.titleKey)
            + ActionGroup.allCases.map(\.titleKey)
            + UnavailableReason.allCases.map(\.key)
            // The "+" of an edge says which edge it is.
            + edges + edges.map { $0 + ".add" }

        for key in keys {
            for language in Self.languages {
                let units = strings[key]?.localizations?[language]?.units ?? []
                #expect(!units.isEmpty && units.allSatisfy { !$0.value.isEmpty }, "\(key) has no \(language) text")
            }
        }
    }

    @Test func everyStringHasBothLanguages() throws {
        let strings = try Self.catalog().strings
        #expect(!strings.isEmpty)

        for (key, entry) in strings {
            #expect(entry.extractionState != "stale", "\(key) is stale")
            for language in Self.languages {
                let localization = entry.localizations?[language]
                let units = localization?.units ?? []
                #expect(!units.isEmpty, "\(key) has no \(language) text")
                #expect(
                    units.allSatisfy { $0.state == "translated" && !$0.value.isEmpty },
                    "\(key) is not fully translated to \(language)"
                )
                if let plural = localization?.variations?["plural"] {
                    #expect(plural["one"] != nil && plural["other"] != nil, "\(key) lacks a \(language) plural case")
                }
            }
        }
    }
}
