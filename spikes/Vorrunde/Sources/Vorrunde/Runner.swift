import AppKit
import SwiftUI

/// Ergebnisprotokoll. Wird nach jedem Abschnitt geschrieben, damit ein Absturz nichts kostet.
struct Report {
    struct Section: Codable {
        var title: String
        var verdict: String
        var lines: [[String]]
    }

    var sections: [Section] = []
    let markdownURL: URL

    mutating func add(_ title: String, verdict: String, _ lines: [(String, String)]) {
        sections.append(Section(title: title, verdict: verdict, lines: lines.map { [$0.0, $0.1] }))
        write()
    }

    func write() {
        let version = ProcessInfo.processInfo.operatingSystemVersionString
        let stamp = ISO8601DateFormatter().string(from: Date())
        var md = "# Vorversuche – Ergebnis\n\nErzeugt von `spikes/Vorrunde` am \(stamp), macOS \(version).\n"
        for section in sections {
            md += "\n## \(section.title)\n\n**Ergebnis:** \(section.verdict)\n\n"
            if !section.lines.isEmpty {
                md += "| Messung | Wert |\n|---|---|\n"
                for line in section.lines { md += "| \(line[0]) | \(line[1].replacingOccurrences(of: "|", with: "/")) |\n" }
            }
        }
        try? FileManager.default.createDirectory(at: markdownURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? md.write(to: markdownURL, atomically: true, encoding: .utf8)
        if let json = try? JSONEncoder().encode(sections) {
            try? json.write(to: markdownURL.deletingPathExtension().appendingPathExtension("json"))
        }
    }
}

@MainActor
final class Runner: ObservableObject {
    @Published var step = ""
    @Published var title = ""
    @Published var text = ""
    @Published var status = ""
    @Published var buttons: [String] = []

    var report: Report
    private var answer: CheckedContinuation<String, Never>?
    private var pressed: String?

    init(reportURL: URL) { report = Report(markdownURL: reportURL) }

    func show(_ step: String, _ title: String, _ text: String) {
        self.step = step
        self.title = title
        self.text = text
        status = ""
    }

    func ask(_ options: [String]) async -> String {
        buttons = options
        let choice = await withCheckedContinuation { answer = $0 }
        buttons = []
        return choice
    }

    func press(_ button: String) {
        if let answer {
            self.answer = nil
            answer.resume(returning: button)
        } else {
            pressed = button
        }
    }

    /// Wartet, bis die Bedingung gilt. Gibt false zurück bei Zeitablauf oder „Überspringen“.
    func wait(timeout: Double, tick: (() -> Void)? = nil, until condition: () -> Bool) async -> Bool {
        pressed = nil
        buttons = ["Überspringen"]
        defer { buttons = [] }
        let start = Date()
        while Date().timeIntervalSince(start) < timeout {
            if condition() { return true }
            if pressed != nil { return false }
            tick?()
            await pause(40)
        }
        return false
    }

    func pause(_ milliseconds: Int) async {
        try? await Task.sleep(nanoseconds: UInt64(milliseconds) * 1_000_000)
    }
}

struct RunnerView: View {
    @ObservedObject var runner: Runner

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(runner.step).font(.caption).foregroundStyle(.secondary)
            Text(runner.title).font(.title2.bold())
            Text(runner.text).font(.title3).fixedSize(horizontal: false, vertical: true)
            Text(runner.status).font(.system(.callout, design: .monospaced)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack {
                ForEach(runner.buttons, id: \.self) { label in
                    Button(label) { runner.press(label) }.controlSize(.large)
                }
            }
        }
        .padding(20)
        .frame(width: 540, height: 380, alignment: .topLeading)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let runner: Runner
    var panel: NSPanel?

    init(runner: Runner) { self.runner = runner }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Das Feld nimmt den Fokus nicht: Die App im Vordergrund bleibt vorn, so wie später bei Padglide.
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 540, height: 380),
                            styleMask: [.titled, .closable, .nonactivatingPanel, .utilityWindow],
                            backing: .buffered, defer: false)
        panel.title = "Padglide – Vorrunde"
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: RunnerView(runner: runner))
        panel.delegate = self
        if let screen = NSScreen.main {
            let frame = screen.visibleFrame
            panel.setFrameTopLeftPoint(NSPoint(x: frame.maxX - 580, y: frame.maxY - 60))
        }
        panel.orderFrontRegardless()
        self.panel = panel
        Task { @MainActor in
            await runAllSteps(runner)
            NSApp.terminate(nil)
        }
    }

    func windowWillClose(_ notification: Notification) {
        CGAssociateMouseAndMouseCursorPosition(1)
        NSApp.terminate(nil)
    }
}
