import Foundation
import Testing
@testable import PadglideCore

/// A saver on a real folder, with time that passes only when told to.
private final class Bench {
    let directory = FileManager.default.temporaryDirectory.appending(path: "ConfigSaverTests-\(UUID().uuidString)")
    let store: ConfigStore
    private(set) var saver: ConfigSaver!
    var results: [Bool] = []
    private var scheduled: [(TimeInterval, () -> Void)] = []

    init() {
        store = ConfigStore(directory: directory)
        saver = ConfigSaver(store: store, schedule: { [unowned self] in scheduled.append(($0, $1)) })
        saver.onResult = { [unowned self] error in results.append(error == nil) }
    }

    deinit { try? FileManager.default.removeItem(at: directory) }

    /// The oldest timer that is still waiting fires.
    func fireNextTimer() { scheduled.removeFirst().1() }

    var delays: [TimeInterval] { scheduled.map(\.0) }
    var hasFile: Bool { FileManager.default.fileExists(atPath: store.fileURL.path(percentEncoded: false)) }

    func config(edgeWidth: Double) -> Config {
        var config = Config.standard
        config.edgeWidth = edgeWidth
        return config
    }
}

struct ConfigSaverTests {
    private let bench = Bench()

    @Test func manyChangesAreWrittenOnce() {
        for width in [0.12, 0.14, 0.16] { bench.saver.save(bench.config(edgeWidth: width)) }
        #expect(bench.delays == [0.3, 0.3, 0.3])
        bench.fireNextTimer()
        bench.fireNextTimer()
        #expect(!bench.hasFile)
        bench.fireNextTimer()
        #expect(bench.store.load().config.edgeWidth == 0.16)
        #expect(bench.results == [true])
    }

    @Test func flushWritesAtOnceAndOnlyOnce() {
        bench.saver.save(bench.config(edgeWidth: 0.2))
        bench.saver.flush()
        #expect(bench.store.load().config.edgeWidth == 0.2)
        bench.saver.flush()
        bench.fireNextTimer()
        #expect(bench.results == [true])
    }

    @Test func flushWithoutAChangeWritesNothing() {
        bench.saver.flush()
        #expect(!bench.hasFile)
        #expect(bench.results.isEmpty)
    }

    @Test func failureIsReportedAndTheChangeIsKept() throws {
        // A file where the folder should be.
        try Data().write(to: bench.directory)
        bench.saver.save(bench.config(edgeWidth: 0.2))
        bench.fireNextTimer()
        #expect(bench.results == [false])

        try FileManager.default.removeItem(at: bench.directory)
        bench.saver.flush()
        #expect(bench.results == [false, true])
        #expect(bench.store.load().config.edgeWidth == 0.2)
    }
}
