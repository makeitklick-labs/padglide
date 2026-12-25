import AppKit

// Aufruf: Vorrunde [Pfad zur Ergebnisdatei]   oder   Vorrunde --selftest
let arguments = Array(CommandLine.arguments.dropFirst())

if arguments.contains("--selftest") {
    // Nur die Teile, die ohne Mensch und ohne Berechtigung laufen.
    for (key, value) in environmentLines() { print("\(key): \(value)") }
    var probe = BrightnessProbe()
    probe.display()
    probe.keyboard()
    for (key, value) in probe.lines { print("\(key): \(value)") }
    let coreDock = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CoreDockSendNotification") != nil
    print("CoreDockSendNotification vorhanden: \(coreDock ? "ja" : "nein")")
    exit(0)
}

let reportPath = arguments.first { !$0.hasPrefix("--") } ?? "docs/spikes.md"
let delegate = MainActor.assumeIsolated {
    AppDelegate(runner: Runner(reportURL: URL(fileURLWithPath: reportPath)))
}
let application = NSApplication.shared
application.delegate = delegate
application.setActivationPolicy(.accessory)
application.run()
