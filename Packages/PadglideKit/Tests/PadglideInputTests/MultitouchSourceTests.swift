import AppKit
import PadglideCore
import Testing
@testable import PadglideInput

/// A trackpad without hardware. Like the real one it reports from a thread of its own.
private final class FakeTrackpad: Trackpad {
    let id: UInt64
    let isBuiltIn: Bool
    let aspectRatio: Double?
    var canStart = true
    private(set) var startCount = 0
    private(set) var stopCount = 0
    private var onContacts: (([TouchMapping.Contact]) -> Void)?

    init(id: UInt64, isBuiltIn: Bool = true, aspectRatio: Double? = 1.5) {
        self.id = id
        self.isBuiltIn = isBuiltIn
        self.aspectRatio = aspectRatio
    }

    func start(onContacts: @escaping ([TouchMapping.Contact]) -> Void) -> Bool {
        guard canStart else { return false }
        startCount += 1
        self.onContacts = onContacts
        return true
    }

    func stop() {
        stopCount += 1
        onContacts = nil
    }

    /// Returns once the report was handed over; the source has not delivered it yet.
    func report(_ contacts: TouchMapping.Contact...) {
        let onContacts = onContacts
        DispatchQueue.global().sync { onContacts?(contacts) }
    }
}

@MainActor
private final class Bench {
    var trackpads: [FakeTrackpad]
    let wakeCenter = NotificationCenter()
    var now: TimeInterval = 100
    private(set) var frames: [TouchFrame] = []
    private(set) lazy var source = MultitouchSource(
        listTrackpads: { [unowned self] in trackpads },
        wakeCenter: wakeCenter,
        clock: { [unowned self] in now }
    )

    init(_ trackpads: FakeTrackpad...) {
        self.trackpads = trackpads
        source.onFrame = { [unowned self] in
            #expect(Thread.isMainThread)
            frames.append($0)
        }
    }

    /// The finger identifiers of the frames that arrived since the last call.
    func takeFingers() async -> [[Int32]] {
        await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
        defer { frames = [] }
        return frames.map { $0.touches.map(\.id) }
    }
}

@MainActor
struct MultitouchSourceTests {
    private func finger(_ id: Int32, state: Int32 = 4) -> TouchMapping.Contact {
        (id: id, state: state, x: 0.5, y: 0.5)
    }

    // MARK: Start and stop

    @Test func startDeliversAnEmptyFrameFirst() async {
        let pad = FakeTrackpad(id: 1)
        let bench = Bench(pad)
        #expect(!bench.source.isRunning)
        #expect(bench.source.start())
        #expect(bench.source.isRunning)
        pad.report(finger(1))
        #expect(await bench.takeFingers() == [[], [1]])
    }

    @Test func realAndSyntheticFramesShareTheClock() async {
        let pad = FakeTrackpad(id: 1)
        let bench = Bench(pad)
        bench.source.start()
        bench.now = 101
        pad.report(finger(1))
        // Stamped when the report came in, not when the main thread got round to it.
        bench.now = 150
        await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
        #expect(bench.frames.map(\.time) == [100, 101])
    }

    @Test func startFailsWithoutAStartableTrackpad() async {
        let pad = FakeTrackpad(id: 1)
        pad.canStart = false
        for bench in [Bench(), Bench(pad)] {
            #expect(!bench.source.start())
            #expect(!bench.source.isRunning)
            #expect(await bench.takeFingers() == [])
        }
    }

    @Test func repeatedCallsAreHarmless() async {
        let pad = FakeTrackpad(id: 1)
        let bench = Bench(pad)
        bench.source.stop()
        #expect(bench.source.start())
        #expect(bench.source.start())
        #expect(pad.startCount == 1)
        #expect(await bench.takeFingers() == [[]])
        bench.source.stop()
        bench.source.stop()
        #expect(pad.stopCount == 1)
        #expect(!bench.source.isRunning)
    }

    @Test func nothingArrivesAfterStop() async {
        let pad = FakeTrackpad(id: 1)
        let bench = Bench(pad)
        bench.source.start()
        _ = await bench.takeFingers()
        pad.report(finger(1))
        bench.source.stop()
        #expect(await bench.takeFingers() == [])
        // Nor does the old report slip into a new run.
        bench.source.start()
        pad.report(finger(2))
        bench.source.stop()
        bench.source.start()
        #expect(await bench.takeFingers() == [[], []])
    }

    @Test func releasingTheSourceStopsTheTrackpad() {
        let pad = FakeTrackpad(id: 1)
        var source: MultitouchSource? = MultitouchSource(listTrackpads: { [pad] })
        source?.start()
        weak let released = source
        source = nil
        #expect(released == nil)
        #expect(pad.stopCount == 1)
    }

    // MARK: Restart

    @Test func wakeRestartsWithTheCurrentTrackpads() async {
        let old = FakeTrackpad(id: 1)
        let new = FakeTrackpad(id: 1)
        let bench = Bench(old)
        bench.source.start()
        old.report(finger(1))
        bench.trackpads = [new]
        bench.wakeCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
        #expect(old.stopCount == 1)
        new.report(finger(2))
        // The report of the old trackpad was still queued and is dropped.
        #expect(await bench.takeFingers() == [[], [], [2]])

        bench.source.stop()
        bench.wakeCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
        #expect(new.startCount == 1)
    }

    @Test func restartsOnlyWhenTheTrackpadsChange() async {
        let builtIn = FakeTrackpad(id: 1)
        let external = FakeTrackpad(id: 2, isBuiltIn: false)
        let bench = Bench(builtIn)
        bench.source.start()
        bench.source.checkTrackpads()
        #expect(builtIn.startCount == 1)

        bench.trackpads = [builtIn, external]
        bench.source.checkTrackpads()
        bench.trackpads = [external, builtIn]
        bench.source.checkTrackpads()
        #expect((builtIn.startCount, builtIn.stopCount) == (2, 1))
        #expect((external.startCount, external.stopCount) == (1, 0))
        #expect(await bench.takeFingers() == [[], []])
    }

    @Test func losingTheLastTrackpadLiftsTheFingersAndItsReturnIsNoticed() async {
        let pad = FakeTrackpad(id: 1)
        let bench = Bench(pad)
        bench.source.start()
        pad.report(finger(1))
        #expect(await bench.takeFingers() == [[], [1]])

        bench.trackpads = []
        bench.source.checkTrackpads()
        #expect(!bench.source.isRunning)
        bench.source.checkTrackpads()
        #expect(await bench.takeFingers() == [[]])

        bench.trackpads = [pad]
        bench.source.checkTrackpads()
        #expect(bench.source.isRunning)
        #expect(await bench.takeFingers() == [[]])
    }

    // MARK: Several trackpads

    @Test func onlyOneTrackpadAtATimeIsHeard() async {
        let first = FakeTrackpad(id: 1)
        let second = FakeTrackpad(id: 2, isBuiltIn: false)
        let bench = Bench(first, second)
        bench.source.start()
        first.report(finger(1))
        second.report(finger(2))
        second.report()
        first.report(finger(1))
        first.report(finger(1, state: 7))
        second.report(finger(2))
        #expect(await bench.takeFingers() == [[], [1], [1], [], [2]])
    }

    /// Its touchdown was dropped, so letting it in later would look like a finger that has just landed.
    @Test func aFingerThatLandedUnheardStaysUnheardUntilItLifts() async {
        let first = FakeTrackpad(id: 1)
        let second = FakeTrackpad(id: 2, isBuiltIn: false)
        let bench = Bench(first, second)
        bench.source.start()
        first.report(finger(1))
        second.report(finger(2))
        first.report()
        second.report(finger(2))
        second.report()
        second.report(finger(3))
        #expect(await bench.takeFingers() == [[], [1], [], [], [3]])
    }

    // MARK: Aspect ratio

    @Test func aspectRatioComesFromTheBuiltInTrackpad() {
        let external = FakeTrackpad(id: 2, isBuiltIn: false, aspectRatio: 1.4)
        #expect(Bench(external, FakeTrackpad(id: 1, aspectRatio: 1.6)).source.aspectRatio == 1.6)
        #expect(Bench(external).source.aspectRatio == 1.625)
        #expect(Bench(FakeTrackpad(id: 1, aspectRatio: nil)).source.aspectRatio == 1.625)
    }

    // MARK: The real framework

    @Test(.enabled(if: ProcessInfo.processInfo.environment["PADGLIDE_SYSTEM_TESTS"] == "1"))
    func deviceListIsNotEmpty() {
        let source = MultitouchSource()
        var frames: [TouchFrame] = []
        source.onFrame = { frames.append($0) }
        for run in 1...3 {
            #expect(source.start())
            #expect(source.isRunning)
            #expect(frames.count == run)
            source.stop()
            #expect(!source.isRunning)
        }
        #expect(frames.allSatisfy { $0.touches.isEmpty })
    }
}
