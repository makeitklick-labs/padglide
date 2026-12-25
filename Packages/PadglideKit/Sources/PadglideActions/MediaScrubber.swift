import AppKit
import PadglideCore

/// Reads and sets the position in the current track of Music or Spotify.
///
/// Only talks to a player that is already running and never starts one.
///
/// A player takes its time with a new position: Music was measured at about 550 ms for a streamed track. So a
/// position is handed over away from the main thread, and while the player is busy only the latest one is kept.
/// Reading takes about 50 ms and happens once, when a slide begins.
final class MediaScrubber: MediaScrubbing {
    enum Player: String, CaseIterable {
        case music = "com.apple.Music"
        case spotify = "com.spotify.client"

        /// The unit in which the player gives the length of a track.
        var unitsPerSecond: Double { self == .spotify ? 1000 : 1 }
    }

    private let isReachable: (Player) -> Bool
    private let run: (String) -> NSAppleEventDescriptor?
    /// Gives a player a position and returns when it has taken it, or `false` if it did not. Not on the main thread.
    private let write: (Player, Double) -> Bool
    private let offMain: (@escaping () -> Void) -> Void
    private let onMain: (@escaping () -> Void) -> Void

    /// The player that the last state came from.
    private var current: Player?
    /// A position that waits for the player to finish the one before.
    private var waiting: Double?
    /// The position the player is taking right now.
    private var underway: Double?
    /// The player did not take a position. Until the next state is read, it gets no more.
    private var hasFailed = false

    convenience init() {
        let consent = AutomationConsent()
        let queue = DispatchQueue(label: "de.pg-development.padglide.media", qos: .userInitiated)
        self.init(
            isReachable: { player in
                !NSRunningApplication.runningApplications(withBundleIdentifier: player.rawValue).isEmpty
                    && consent.isGranted(for: player.rawValue)
            },
            run: { source in
                var error: NSDictionary?
                let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
                return error == nil ? result : nil
            },
            write: Self.send,
            offMain: { work in queue.async(execute: work) },
            onMain: { work in DispatchQueue.main.async(execute: work) }
        )
    }

    init(
        isReachable: @escaping (Player) -> Bool,
        run: @escaping (String) -> NSAppleEventDescriptor?,
        write: @escaping (Player, Double) -> Bool,
        offMain: @escaping (@escaping () -> Void) -> Void,
        onMain: @escaping (@escaping () -> Void) -> Void
    ) {
        self.isReachable = isReachable
        self.run = run
        self.write = write
        self.offMain = offMain
        self.onMain = onMain
    }

    /// If both players have a track, the one that is playing counts.
    func state() -> (position: Double, duration: Double)? {
        hasFailed = false
        var found: (player: Player, position: Double, duration: Double)?
        for player in Player.allCases where isReachable(player) {
            guard let track = track(of: player) else { continue }
            if track.isPlaying {
                found = (player, track.position, track.duration)
                break
            }
            found = found ?? (player, track.position, track.duration)
        }
        // What was meant for another player is not meant for this one.
        if found?.player != current { waiting = nil }
        let hadPlayer = current
        current = found?.player
        guard let found else { return nil }
        // A player that has not caught up yet still reports where it was. The slide goes on from where the last
        // one wanted to be.
        let wanted = found.player == hadPlayer ? waiting ?? underway : nil
        return (wanted ?? found.position, found.duration)
    }

    /// Returns at once. `false` if there is no player, or if it did not take the last position.
    func setPosition(_ seconds: Double) -> Bool {
        if current == nil { _ = state() }
        guard current != nil, !hasFailed else { return false }
        waiting = max(seconds, 0)
        writeNext()
        return true
    }

    private func writeNext() {
        guard underway == nil, let position = waiting, let player = current else { return }
        waiting = nil
        underway = position
        offMain { [write, onMain, weak self] in
            let wasTaken = write(player, position)
            onMain { self?.finishWrite(wasTaken) }
        }
    }

    private func finishWrite(_ wasTaken: Bool) {
        underway = nil
        if !wasTaken {
            hasFailed = true
            waiting = nil
        }
        writeNext()
    }

    /// Sets the property `player position` with an Apple event. Unlike `NSAppleScript`, this may run on any thread.
    /// The event goes to the running process, so it can never start a player.
    private static func send(to player: Player, _ seconds: Double) -> Bool {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: player.rawValue).first else {
            return false
        }
        let property = NSAppleEventDescriptor.record()
        property.setDescriptor(NSAppleEventDescriptor(typeCode: DescType(cProperty)), forKeyword: AEKeyword(keyAEDesiredClass))
        property.setDescriptor(NSAppleEventDescriptor(enumCode: OSType(formPropertyID)), forKeyword: AEKeyword(keyAEKeyForm))
        property.setDescriptor(NSAppleEventDescriptor(typeCode: playerPosition), forKeyword: AEKeyword(keyAEKeyData))
        property.setDescriptor(NSAppleEventDescriptor.null(), forKeyword: AEKeyword(keyAEContainer))
        guard let specifier = property.coerce(toDescriptorType: DescType(typeObjectSpecifier)) else { return false }

        let event = NSAppleEventDescriptor(
            eventClass: AEEventClass(kAECoreSuite), eventID: AEEventID(kAESetData),
            targetDescriptor: NSAppleEventDescriptor(processIdentifier: app.processIdentifier),
            returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID)
        )
        event.setParam(specifier, forKeyword: AEKeyword(keyDirectObject))
        event.setParam(NSAppleEventDescriptor(double: seconds), forKeyword: AEKeyword(keyAEData))
        guard let reply = try? event.sendEvent(options: [.waitForReply, .neverInteract], timeout: writeTimeout) else {
            return false
        }
        return (reply.paramDescriptor(forKeyword: AEKeyword(keyErrorNumber))?.int32Value ?? 0) == 0
    }

    /// "pPos", the code of `player position` in the scripting dictionaries of Music and of Spotify.
    private static let playerPosition: OSType = 0x7050_6F73
    /// Well above what a player needs, so that a slow one is not taken for a missing one.
    private static let writeTimeout: TimeInterval = 3

    private func track(of player: Player) -> (isPlaying: Bool, position: Double, duration: Double)? {
        let script = Self.script(for: player, """
            if player state is stopped then return {}
            return {player state is playing, player position, duration of current track}
            """)
        guard let result = run(script), result.numberOfItems == 3,
              let isPlaying = result.atIndex(1)?.booleanValue,
              let position = result.atIndex(2)?.doubleValue,
              let duration = result.atIndex(3)?.doubleValue, duration > 0 else { return nil }
        return (isPlaying, position, duration / player.unitsPerSecond)
    }

    /// `tell` would start the player if it has quit in the meantime. The time limit keeps a player that hangs from
    /// blocking the app.
    private static func script(for player: Player, _ commands: String) -> String {
        """
        if application id "\(player.rawValue)" is running then
        with timeout of 1 second
        tell application id "\(player.rawValue)"
        \(commands)
        end tell
        end timeout
        end if
        """
    }
}

/// The permission to control another app, which macOS asks the user for.
private final class AutomationConsent {
    private var isAsking = false

    /// If the user has not been asked yet, starts asking and returns `false` for now. Waiting for the answer here
    /// would block the main thread, and with it the event tap that holds the pointer during a gesture.
    func isGranted(for bundleID: String) -> Bool {
        let status = Self.status(for: bundleID, asking: false)
        if status == OSStatus(errAEEventWouldRequireUserConsent), !isAsking {
            isAsking = true
            DispatchQueue.global(qos: .userInitiated).async {
                _ = Self.status(for: bundleID, asking: true)
                DispatchQueue.main.async { self.isAsking = false }
            }
        }
        return status == noErr
    }

    private static func status(for bundleID: String, asking: Bool) -> OSStatus {
        let target = NSAppleEventDescriptor(bundleIdentifier: bundleID)
        return withExtendedLifetime(target) {
            AEDeterminePermissionToAutomateTarget(target.aeDesc, typeWildCard, typeWildCard, asking)
        }
    }
}
