import Foundation
import Testing
@testable import PadglideActions

struct MediaScrubberTests {
    /// Players that answer the scripts. Nothing is sent to a real one.
    private final class Players {
        var tracks: [MediaScrubber.Player: (isPlaying: Bool, position: Double, duration: Double)] = [:]
        var reachable: Set<MediaScrubber.Player> = []
        private(set) var scripts: [String] = []
        /// The positions the players were given, in order.
        private(set) var written: [(player: MediaScrubber.Player, position: Double)] = []
        var takesPositions = true
        /// What waits to run away from the main thread. A player takes its time, so the tests decide when.
        private var waiting: [() -> Void] = []

        func write(_ position: Double, to player: MediaScrubber.Player) -> Bool {
            written.append((player, position))
            return takesPositions
        }

        func later(_ work: @escaping () -> Void) {
            waiting.append(work)
        }

        /// Lets the player finish what it was given, but not what that leads to.
        func finishOneWrite() {
            if !waiting.isEmpty { waiting.removeFirst()() }
        }

        func finishAllWrites() {
            while !waiting.isEmpty { finishOneWrite() }
        }

        func run(_ script: String) -> NSAppleEventDescriptor? {
            scripts.append(script)
            let player = MediaScrubber.Player.allCases.first { script.contains($0.rawValue) }
            let list = NSAppleEventDescriptor.list()
            if let track = player.flatMap({ tracks[$0] }) {
                list.insert(NSAppleEventDescriptor(boolean: track.isPlaying), at: 0)
                list.insert(NSAppleEventDescriptor(double: track.position), at: 0)
                list.insert(NSAppleEventDescriptor(double: track.duration), at: 0)
            }
            return list
        }
    }

    private let players = Players()
    private let scrubber: MediaScrubber

    init() {
        scrubber = MediaScrubber(
            isReachable: { [players] in players.reachable.contains($0) },
            run: { [players] in players.run($0) },
            write: { [players] in players.write($1, to: $0) },
            offMain: { [players] in players.later($0) },
            onMain: { $0() }
        )
    }

    @Test func sendsNothingToAPlayerThatIsNotRunning() {
        #expect(scrubber.state() == nil)
        #expect(!scrubber.setPosition(10))
        players.finishAllWrites()
        #expect(players.scripts.isEmpty)
        #expect(players.written.isEmpty)
    }

    @Test func playerWithoutTrackHasNoState() {
        players.reachable = [.music]
        #expect(scrubber.state() == nil)
        #expect(!scrubber.setPosition(10))
    }

    @Test func musicCountsInSeconds() throws {
        players.reachable = [.music]
        players.tracks = [.music: (true, 50, 200)]
        let state = try #require(scrubber.state())
        #expect(state.position == 50)
        #expect(state.duration == 200)
    }

    @Test func spotifyGivesTheDurationInMilliseconds() throws {
        players.reachable = [.spotify]
        players.tracks = [.spotify: (true, 50, 200_000)]
        let state = try #require(scrubber.state())
        #expect(state.position == 50)
        #expect(state.duration == 200)
    }

    @Test func thePlayingOneCounts() throws {
        players.reachable = [.music, .spotify]
        players.tracks = [.music: (false, 1, 100), .spotify: (true, 50, 200_000)]
        #expect(try #require(scrubber.state()).position == 50)
        #expect(scrubber.setPosition(70))
        players.finishAllWrites()
        #expect(players.written.map(\.player) == [.spotify])
        #expect(players.written.map(\.position) == [70])
    }

    @Test func aPausedOneCountsIfNoneIsPlaying() throws {
        players.reachable = [.music, .spotify]
        players.tracks = [.music: (false, 1, 100)]
        #expect(try #require(scrubber.state()).position == 1)
        #expect(scrubber.setPosition(-3))
        players.finishAllWrites()
        #expect(players.written.map(\.position) == [0])
    }

    /// `tell` starts a player that is not running. Whatever is asked may only be asked if it still runs.
    @Test(arguments: MediaScrubber.Player.allCases)
    func theScriptIsGuardedAgainstStartingThePlayer(player: MediaScrubber.Player) throws {
        players.reachable = [player]
        players.tracks = [player: (true, 50, 200_000)]
        _ = scrubber.state()
        #expect(players.scripts.count == 1)
        let lines = try #require(players.scripts.first).split(separator: "\n").map(String.init)
        #expect(lines.first == "if application id \"\(player.rawValue)\" is running then")
        #expect(lines.last == "end if")
        // Everything that addresses a player lies inside the guard, and it addresses only this one.
        #expect(lines.filter { $0.hasPrefix("tell ") } == ["tell application id \"\(player.rawValue)\""])
        #expect(lines.filter { $0.hasPrefix("if application") || $0 == "end if" }.count == 2)
    }

    // MARK: A player takes its time

    private func playMusic() {
        players.reachable = [.music]
        players.tracks = [.music: (true, 50, 200)]
        _ = scrubber.state()
    }

    /// Music needs half a second to take a position. A slide must not wait for that.
    @Test func settingThePositionDoesNotWaitForThePlayer() {
        playMusic()
        #expect(scrubber.setPosition(70))
        #expect(players.written.isEmpty)
        players.finishAllWrites()
        #expect(players.written.map(\.position) == [70])
    }

    @Test func whileThePlayerIsBusyOnlyTheLatestPositionIsKept() {
        playMusic()
        #expect(scrubber.setPosition(60))
        #expect(scrubber.setPosition(70))
        #expect(scrubber.setPosition(80))
        players.finishOneWrite()
        #expect(players.written.map(\.position) == [60])
        players.finishOneWrite()
        #expect(players.written.map(\.position) == [60, 80])
        players.finishAllWrites()
        #expect(players.written.count == 2)
    }

    @Test func aPositionThatIsAlreadyOnItsWayIsNotSentTwice() {
        playMusic()
        #expect(scrubber.setPosition(60))
        players.finishAllWrites()
        #expect(players.written.map(\.position) == [60])
    }

    /// The player has quit, or the permission is gone.
    @Test func afterAPositionThePlayerDidNotTakeTheSlideIsOver() {
        playMusic()
        players.takesPositions = false
        #expect(scrubber.setPosition(60))
        #expect(scrubber.setPosition(70))
        players.finishAllWrites()
        #expect(players.written.map(\.position) == [60])
        #expect(!scrubber.setPosition(80))
        players.finishAllWrites()
        #expect(players.written.count == 1)
    }

    @Test func theNextSlideTriesAgain() {
        playMusic()
        players.takesPositions = false
        #expect(scrubber.setPosition(60))
        players.finishAllWrites()
        players.takesPositions = true
        #expect(scrubber.state() != nil)
        #expect(scrubber.setPosition(70))
        players.finishAllWrites()
        #expect(players.written.map(\.position) == [60, 70])
    }

    /// The player still reports where it was. The next slide must not jump back there.
    @Test func aSlideThatBeginsBeforeThePlayerHasCaughtUpGoesOnFromTheWantedPosition() throws {
        playMusic()
        #expect(scrubber.setPosition(60))
        #expect(scrubber.setPosition(120))
        #expect(try #require(scrubber.state()).position == 120)
        players.finishOneWrite()
        #expect(try #require(scrubber.state()).position == 120)
        players.finishAllWrites()
        // Now the player has it, and its own answer counts again.
        #expect(try #require(scrubber.state()).position == 50)
    }

    @Test func aPositionForOnePlayerIsNotCarriedToAnother() throws {
        playMusic()
        #expect(scrubber.setPosition(120))
        players.reachable = [.spotify]
        players.tracks = [.spotify: (true, 10, 200_000)]
        #expect(try #require(scrubber.state()).position == 10)
    }
}
