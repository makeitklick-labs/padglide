import AppKit
import PadglideCore

/// Commands to the system that need no key press.
final class SystemCommands: SystemCommanding {
    private let history = AppHistory()

    func sleepDisplay() -> Bool {
        Self.launch("/usr/bin/pmset", ["displaysleepnow"])
    }

    func openMissionControl() -> Bool {
        open(path: "/System/Applications/Mission Control.app")
    }

    func coreDock(_ notification: String) -> Bool {
        typealias Send = @convention(c) (CFString, Int32) -> Void
        let everywhere = UnsafeMutableRawPointer(bitPattern: -2)  // RTLD_DEFAULT
        guard let symbol = dlsym(everywhere, "CoreDockSendNotification") else { return false }
        unsafeBitCast(symbol, to: Send.self)(notification as CFString, 0)
        return true
    }

    func open(path: String) -> Bool {
        guard FileManager.default.fileExists(atPath: path) else { return false }
        return NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }

    func open(link: String) -> Bool {
        guard let url = URL(string: link), url.scheme != nil else { return false }
        return NSWorkspace.shared.open(url)
    }

    func activatePreviousApp() -> Bool {
        guard let url = history.previous?.bundleURL else { return false }
        // `NSRunningApplication.activate` is only a request, which macOS may ignore if it comes from an app in the
        // background.
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: configuration)
        return true
    }

    func hotKey(_ id: Int) -> (stroke: KeyStroke, isEnabled: Bool) {
        SymbolicHotKeys.read(id)
    }

    func shortcutNames() -> [String] {
        let output = Pipe()
        guard Self.launch("/usr/bin/shortcuts", ["list"], output: output) else { return [] }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        return String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline).map(String.init)
    }

    func runShortcut(_ name: String) -> Bool {
        Self.launch("/usr/bin/shortcuts", ["run", name])
    }

    /// Returns whether the tool started. Does not wait for it.
    private static func launch(_ tool: String, _ arguments: [String], output: Pipe? = nil) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output ?? FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            return true
        } catch {
            return false
        }
    }
}
