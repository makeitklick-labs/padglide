import AppKit
import CMultitouch

final class Box<T> {
    var value: T
    init(_ value: T) { self.value = value }
}

func environmentLines() -> [(String, String)] {
    [
        ("macOS", ProcessInfo.processInfo.operatingSystemVersionString),
        ("Bedienungshilfen erteilt", AXIsProcessTrusted() ? "ja" : "nein"),
        ("Ereignisse mitlesen erlaubt", CGPreflightListenEventAccess() ? "ja" : "nein"),
        ("Ereignisse senden erlaubt", CGPreflightPostEventAccess() ? "ja" : "nein"),
        ("Trackpads", TouchMonitor.shared.deviceSummaries().joined(separator: "; ")),
    ]
}

@MainActor
func runAllSteps(_ r: Runner) async {
    let touch = TouchMonitor.shared
    r.report.add("Umgebung", verdict: "erfasst", environmentLines())

    r.show("Start", "Vorrunde für Padglide",
           "Sieben kurze Versuche, etwa zehn Minuten. Bitte am eingebauten Trackpad arbeiten und den Anweisungen hier folgen. Dieses Fenster bleibt sichtbar, nimmt aber nicht den Fokus.")
    _ = await r.ask(["Los"])

    await stepFingers(r, touch)
    let trusted = await stepAccessibility(r)
    await stepCursor(r, touch, trusted: trusted)
    await stepKeys(r, trusted: trusted)
    await stepBrightness(r)
    await stepMissionControl(r, trusted: trusted)
    await stepHaptics(r, touch)
    await stepGestures(r, touch, trusted: trusted)

    touch.stop()
    r.show("Fertig", "Danke, das war alles", "Das Ergebnis liegt in \(r.report.markdownURL.path).")
    _ = await r.ask(["Schließen"])
}

// MARK: - 1 Fingerdaten

@MainActor
private func fingerStatus(_ touch: TouchMonitor) -> String {
    let positions = touch.fingers.map { String(format: "(%.2f, %.2f)", $0.x, $0.y) }.joined(separator: " ")
    return "Bilder: \(touch.frames)   Finger: \(touch.fingers.count)   \(positions)"
}

@MainActor
private func stepFingers(_ r: Runner, _ touch: TouchMonitor) async {
    let trustedBefore = AXIsProcessTrusted(), listenBefore = CGPreflightListenEventAccess()
    r.show("1 / 7", "Fingerdaten", "Lege zwei Finger aufs Trackpad und bewege sie ein wenig.")
    touch.start()
    let seen = await r.wait(timeout: 60, tick: { r.status = fingerStatus(touch) }) {
        touch.framesWithContact > 20 && touch.maxFingers >= 2
    }

    var corner = "nicht gemessen"
    if seen {
        r.show("1 / 7", "Fingerdaten", "Gut. Jetzt alle Finger abheben.")
        _ = await r.wait(timeout: 20, tick: { r.status = fingerStatus(touch) }) { touch.fingers.isEmpty }
        r.show("1 / 7", "Fingerdaten", "Lege einen Finger in die rechte obere Ecke des Trackpads und halte ihn dort kurz.")
        if await r.wait(timeout: 40, tick: { r.status = fingerStatus(touch) }, until: { touch.fingers.count == 1 }) {
            await r.pause(500)
            if let finger = touch.fingers.first {
                corner = String(format: "x = %.2f, y = %.2f", finger.x, finger.y)
            }
        }
    }

    let states = touch.statesSeen.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)×" }.joined(separator: ", ")
    let verdict: String
    if touch.framesWithContact > 0 {
        verdict = "Fingerdaten kommen an" + (trustedBefore ? "" : ", ohne Bedienungshilfen")
    } else if touch.frames > 0 {
        verdict = "Bilder kommen an, aber kein Finger im erwarteten Zustand (Zustände prüfen)"
    } else {
        verdict = "keine Fingerdaten – Weg B nötig"
    }
    r.report.add("1 · Fingerdaten aus MultitouchSupport", verdict: verdict, [
        ("Geräte gestartet", "\(touch.devices.count)"),
        ("Bilder gesamt", "\(touch.frames)"),
        ("Bilder mit aufliegendem Finger", "\(touch.framesWithContact)"),
        ("meiste Finger zugleich", "\(touch.maxFingers)"),
        ("gesehene Zustandsnummern", states.isEmpty ? "keine" : states),
        ("rechte obere Ecke", corner),
        ("Bedienungshilfen zu dem Zeitpunkt", trustedBefore ? "erteilt" : "nicht erteilt"),
        ("Mitlesen zu dem Zeitpunkt", listenBefore ? "erlaubt" : "nicht erlaubt"),
    ])
}

// MARK: - Berechtigung

@MainActor
private func stepAccessibility(_ r: Runner) async -> Bool {
    if AXIsProcessTrusted() {
        r.report.add("Berechtigung Bedienungshilfen", verdict: "war schon erteilt", [])
        return true
    }
    r.show("Berechtigung", "Bedienungshilfen",
           "macOS zeigt gleich einen Hinweis. Bitte in den Systemeinstellungen unter Datenschutz & Sicherheit → Bedienungshilfen die dort genannte App erlauben. Ich warte hier, bis das erledigt ist.")
    let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
    _ = AXIsProcessTrustedWithOptions(options)
    let granted = await r.wait(timeout: 600) { AXIsProcessTrusted() }
    r.report.add("Berechtigung Bedienungshilfen",
                 verdict: granted ? "während der Vorrunde erteilt" : "nicht erteilt – Teile von 2, 3, 5 und 7 entfallen", [
                     ("Ereignisse senden erlaubt", CGPreflightPostEventAccess() ? "ja" : "nein"),
                     ("Ereignisse mitlesen erlaubt", CGPreflightListenEventAccess() ? "ja" : "nein"),
                 ])
    return granted
}

// MARK: - 2 Mauszeiger

private enum CursorMethod: String, CaseIterable {
    case none = "ohne Eingriff (Vergleich)"
    case associate = "CGAssociateMouseAndMouseCursorPosition"
    case warp = "Zeiger laufend zurücksetzen"
    case dropEvents = "Bewegungsereignisse im Abgriff verwerfen"
}

@MainActor
private func stepCursor(_ r: Runner, _ touch: TouchMonitor, trusted: Bool) async {
    var lines: [(String, String)] = []
    var holding: [String] = []

    for (index, method) in CursorMethod.allCases.enumerated() {
        let label = "2 / 7 · Durchgang \(index + 1) von \(CursorMethod.allCases.count)"
        r.show(label, "Mauszeiger anhalten",
               "Halte ⌘ und kreise mit einem Finger in der Mitte des Trackpads. Weiterkreisen, bis hier „Stopp“ steht.")
        guard await r.wait(timeout: 60, until: { commandHeld() && touch.fingers.count == 1 }) else {
            lines.append((method.rawValue, "übersprungen"))
            continue
        }
        await r.pause(300)

        var tap: Tap?
        if method == .dropEvents {
            tap = trusted ? Tap(location: .cghidEventTap, listenOnly: false, mask: mask([5, 6])) { _, _ in false } : nil
            if tap == nil {
                lines.append((method.rawValue, "Abgriff nicht erstellbar"))
                continue
            }
        }
        let start = cursorLocation()
        touch.resetTravel()
        if method == .associate { CGAssociateMouseAndMouseCursorPosition(0) }

        var maxDistance: CGFloat = 0
        let began = Date()
        while Date().timeIntervalSince(began) < 3 {
            let now = cursorLocation()
            maxDistance = max(maxDistance, hypot(now.x - start.x, now.y - start.y))
            if method == .warp { CGWarpMouseCursorPosition(start) }
            r.status = String(format: "Zeiger %.0f px vom Start, Fingerweg %.2f", maxDistance, touch.travel)
            await r.pause(8)
        }

        if method == .associate { CGAssociateMouseAndMouseCursorPosition(1) }
        tap?.stop()
        let fingerTravel = touch.travel

        r.show(label, "Stopp", "⌘ loslassen.")
        var feeling = "–"
        if method != .none {
            r.text = "⌘ loslassen. Stand der Zeiger still?"
            feeling = await r.ask(["Ja, ganz", "Gezittert", "Nein"])
            if feeling == "Ja, ganz" && fingerTravel > 0.3 { holding.append(method.rawValue) }
        }
        lines.append((method.rawValue, String(format: "Zeiger höchstens %.0f px vom Start, Fingerweg %.2f, Eindruck: %@",
                                               maxDistance, fingerTravel, feeling)))
    }

    let verdict = holding.isEmpty ? "keine Methode hält den Zeiger sauber an" : "hält an: " + holding.joined(separator: "; ")
    r.report.add("2 · Mauszeiger anhalten", verdict: verdict, lines)
}

// MARK: - 3 Tastendrücke

@MainActor
private func stepKeys(_ r: Runner, trusted: Bool) async {
    guard trusted else {
        r.report.add("3 · Künstliche Tastendrücke", verdict: "entfallen (keine Bedienungshilfen)", [])
        return
    }
    r.show("3 / 7", "Künstliche Tastendrücke",
           "Halte nur ⌘ gedrückt und lass sie gedrückt, bis hier „loslassen“ steht. Der Schreibtisch kann dabei kurz wechseln.")
    guard await r.wait(timeout: 60, until: commandHeld) else {
        r.report.add("3 · Künstliche Tastendrücke", verdict: "übersprungen", [])
        return
    }
    await r.pause(300)

    var lines: [(String, String)] = []
    let seen = Box<CGEventFlags?>(nil)
    // Liest die eigenen F18-Drücke am Ende der Kette mit und verschluckt sie, damit keine App sie bekommt.
    let tap = Tap(location: .cgSessionEventTap, place: .tailAppendEventTap, listenOnly: false, mask: mask([10, 11])) { type, event in
        guard event.getIntegerValueField(.keyboardEventKeycode) == Int64(keyF18),
              event.getIntegerValueField(.eventSourceUserData) == markerValue else { return true }
        if type == .keyDown { seen.value = event.flags }
        return false
    }

    var cleanVariants: [String] = []
    if tap == nil {
        lines.append(("Abgriff", "nicht erstellbar"))
    } else {
        let variants: [(String, () -> Void)] = [
            ("⌃F18, privater Zustand", { postKey(keyF18, flags: .maskControl, source: .privateState) }),
            ("⌃F18, HID-Zustand", { postKey(keyF18, flags: .maskControl, source: .hidSystemState) }),
            ("⌃F18, ⌘ vorher künstlich loslassen", {
                postKey(keyLeftCommand, flags: [], source: .privateState, down: false)
                postKey(keyRightCommand, flags: [], source: .privateState, down: false)
                postKey(keyF18, flags: .maskControl, source: .privateState)
            }),
        ]
        for (name, send) in variants {
            seen.value = nil
            let heldBefore = commandHeld()
            send()
            await r.pause(300)
            if let flags = seen.value {
                let clean = flags.contains(.maskControl) && !flags.contains(.maskCommand)
                if clean { cleanVariants.append(name) }
                lines.append((name, "angekommen mit: \(describe(flags)) → \(clean ? "sauber" : "nicht sauber")   (⌘ davor gehalten: \(heldBefore ? "ja" : "nein"), danach laut System: \(commandHeld() ? "ja" : "nein"))"))
            } else {
                lines.append((name, "nicht angekommen"))
            }
        }
    }
    tap?.stop()

    // Schreibtisch wechseln: Erfolg zeigt sich daran, dass macOS den Wechsel meldet.
    let changes = Box(0)
    let observer = NSWorkspace.shared.notificationCenter.addObserver(
        forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { _ in changes.value += 1 }
    let right = symbolicHotKey(81, fallbackKey: keyRightArrow, fallbackFlags: .maskControl)
    let left = symbolicHotKey(79, fallbackKey: keyLeftArrow, fallbackFlags: .maskControl)
    lines.append(("Kürzel „Schreibtisch rechts“", "Taste \(right.key), \(describe(right.flags)), \(right.enabled ? "aktiv" : "abgeschaltet"), \(right.source)"))
    lines.append(("Kürzel „Schreibtisch links“", "Taste \(left.key), \(describe(left.flags)), \(left.enabled ? "aktiv" : "abgeschaltet"), \(left.source)"))

    let modifiersOnly: CGEventFlags = [.maskControl, .maskCommand, .maskAlternate, .maskShift]
    let arrowExtras: CGEventFlags = [.maskSecondaryFn, .maskNumericPad]
    let flagVariants: [(String, (CGEventFlags) -> CGEventFlags)] = [
        ("nur Sondertasten", { $0.intersection(modifiersOnly) }),
        ("mit fn und Ziffernblock", { $0.intersection(modifiersOnly).union(arrowExtras) }),
    ]

    func trySwitch(_ label: String) async -> Bool {
        var anyWorked = false
        for (name, adjust) in flagVariants {
            let before = changes.value
            postKey(right.key, flags: adjust(right.flags), source: .privateState)
            await r.pause(1300)
            let switched = changes.value > before
            if switched {
                anyWorked = true
                postKey(left.key, flags: adjust(left.flags), source: .privateState)
                await r.pause(1300)
            }
            lines.append(("Schreibtisch wechseln, \(label), \(name)", switched ? "gewechselt" : "kein Wechsel"))
        }
        return anyWorked
    }

    let workedWhileHeld = await trySwitch("⌘ gehalten")
    r.show("3 / 7", "Künstliche Tastendrücke", "⌘ jetzt loslassen.")
    _ = await r.wait(timeout: 30) { !commandHeld() }
    var workedReleased = false
    if !workedWhileHeld {
        r.show("3 / 7", "Künstliche Tastendrücke", "Bitte nichts drücken. Der Schreibtisch kann kurz wechseln.")
        await r.pause(600)
        workedReleased = await trySwitch("keine Taste gehalten")
    }
    NSWorkspace.shared.notificationCenter.removeObserver(observer)

    var parts: [String] = []
    parts.append(cleanVariants.isEmpty ? "kein sauberer Weg für Sondertasten" : "sauber: " + cleanVariants.joined(separator: "; "))
    if workedWhileHeld {
        parts.append("Schreibtisch-Wechsel geht bei gehaltenem ⌘")
    } else if workedReleased {
        parts.append("Schreibtisch-Wechsel geht nur ohne gehaltene Taste")
    } else {
        parts.append("Schreibtisch-Wechsel nicht ausgelöst (nur ein Schreibtisch oder Kürzel wirkt nicht)")
    }
    r.report.add("3 · Künstliche Tastendrücke", verdict: parts.joined(separator: " · "), lines)
}

// MARK: - 4 Helligkeit

@MainActor
private func stepBrightness(_ r: Runner) async {
    r.show("4 / 7", "Helligkeit", "Kurz warten. Display und Tastaturbeleuchtung ändern sich für einen Moment und springen zurück.")
    await r.pause(900)
    var probe = BrightnessProbe()
    probe.display()
    probe.keyboard()
    let working = probe.lines.filter { $0.1.hasSuffix("→ funktioniert") }.map(\.0)
    r.report.add("4 · Helligkeit über private Schnittstellen",
                 verdict: working.isEmpty ? "kein direkter Weg funktioniert" : "funktioniert: " + working.joined(separator: ", "),
                 probe.lines)
}

// MARK: - 5 Mission Control

@MainActor
private func stepMissionControl(_ r: Runner, trusted: Bool) async {
    func hotKey(_ id: Int, _ key: CGKeyCode, _ flags: CGEventFlags, arrow: Bool) -> () -> Bool {
        return {
            let entry = symbolicHotKey(id, fallbackKey: key, fallbackFlags: flags)
            guard trusted, entry.enabled else { return false }
            let extras: CGEventFlags = arrow ? [.maskSecondaryFn, .maskNumericPad] : [.maskSecondaryFn]
            postKey(entry.key, flags: entry.flags.union(extras), source: .privateState)
            return true
        }
    }
    let missionControl = URL(fileURLWithPath: "/System/Applications/Mission Control.app")
    let actions: [(String, [(String, () -> Bool)])] = [
        ("Mission Control", [
            ("Mission Control.app öffnen", { NSWorkspace.shared.open(missionControl) }),
            ("CoreDock-Mitteilung com.apple.expose.awake", { coreDockNotify("com.apple.expose.awake") }),
            ("hinterlegtes Tastenkürzel (32)", hotKey(32, 126, .maskControl, arrow: true)),
        ]),
        ("Programmfenster", [
            ("Mission Control.app mit Argument 2", { runMissionControl(argument: "2") }),
            ("CoreDock-Mitteilung com.apple.expose.front.awake", { coreDockNotify("com.apple.expose.front.awake") }),
            ("hinterlegtes Tastenkürzel (33)", hotKey(33, 125, .maskControl, arrow: true)),
        ]),
        ("Schreibtisch einblenden", [
            ("Mission Control.app mit Argument 1", { runMissionControl(argument: "1") }),
            ("CoreDock-Mitteilung com.apple.showdesktop.awake", { coreDockNotify("com.apple.showdesktop.awake") }),
            ("hinterlegtes Tastenkürzel (36)", hotKey(36, 103, [], arrow: false)),
        ]),
    ]

    var lines: [(String, String)] = []
    var summary: [String] = []
    for (action, methods) in actions {
        var winner: String?
        for (name, trigger) in methods {
            r.show("5 / 7", action,
                   "Ich löse „\(action)“ aus und nach zwei Sekunden noch einmal, damit es wieder zugeht. Bitte nur zuschauen.")
            r.status = name
            await r.pause(1800)
            guard trigger() else {
                lines.append(("\(action): \(name)", "nicht ausführbar"))
                continue
            }
            await r.pause(2000)
            _ = trigger()
            await r.pause(1300)
            r.text = "Was ist passiert? Falls noch etwas offen ist: Esc drücken."
            let answer = await r.ask(["Auf und wieder zu", "Auf, aber nicht zu", "Nichts passiert"])
            lines.append(("\(action): \(name)", answer))
            if answer != "Nichts passiert" {
                winner = name
                break
            }
        }
        summary.append("\(action): \(winner ?? "kein Weg")")
    }
    r.report.add("5 · Mission Control, Programmfenster, Schreibtisch", verdict: summary.joined(separator: " · "), lines)
}

// MARK: - 6 Haptik

@MainActor
private func stepHaptics(_ r: Runner, _ touch: TouchMonitor) async {
    var lines: [(String, String)] = []
    var verdict = "keine Haptik"

    r.show("6 / 7", "Haptik", "Lege einen Finger aufs Trackpad und lass ihn liegen. Gleich tickt es fünfmal.")
    guard await r.wait(timeout: 60, until: { !touch.fingers.isEmpty }) else {
        r.report.add("6 · Haptik", verdict: "übersprungen", [])
        return
    }
    await r.pause(700)
    for _ in 0..<5 {
        hapticViaAppKit()
        await r.pause(350)
    }
    r.text = "Hast du das Ticken gespürt?"
    let first = await r.ask(["Gespürt", "Nichts gespürt"])
    lines.append(("NSHapticFeedbackManager, App im Hintergrund", first))

    if first == "Gespürt" {
        verdict = "NSHapticFeedbackManager reicht"
    } else {
        r.show("6 / 7", "Haptik, zweiter Weg", "Finger wieder auflegen und liegen lassen. Wieder fünf Ticks.")
        if await r.wait(timeout: 60, until: { !touch.fingers.isEmpty }) {
            await r.pause(700)
            let device = touch.devices.first { MTDeviceIsBuiltIn($0) } ?? touch.devices.first
            if let device, let actuator = Actuator(device: device) {
                var codes: [Int32] = []
                for _ in 0..<5 {
                    codes.append(actuator.tick())
                    await r.pause(350)
                }
                r.text = "Hast du das Ticken gespürt?"
                let second = await r.ask(["Gespürt", "Nichts gespürt"])
                lines.append(("MTActuator", "\(second), Rückgaben \(codes)"))
                if second == "Gespürt" { verdict = "nur über MTActuator" }
            } else {
                lines.append(("MTActuator", "nicht zu öffnen"))
            }
        }
    }
    r.report.add("6 · Haptik", verdict: verdict, lines)
}

// MARK: - 7 Systemgesten

@MainActor
private func stepGestures(_ r: Runner, _ touch: TouchMonitor, trusted: Bool) async {
    var lines: [(String, String)] = []
    var parts: [String] = []

    r.show("7 / 7", "Mitteilungszentrale",
           "Halte ⌘ und wische mit zwei Fingern vom rechten Rand nach links, so wie man die Mitteilungszentrale öffnet. Dann Finger abheben.")
    if await r.wait(timeout: 60, until: { commandHeld() && touch.fingers.count == 2 && touch.fingers.contains { $0.x > 0.8 } }) {
        _ = await r.wait(timeout: 10) { touch.fingers.isEmpty }
        await r.pause(800)
        r.text = "⌘ loslassen. Ist die Mitteilungszentrale aufgegangen?"
        let answer = await r.ask(["Ging auf", "Ging nicht auf"])
        lines.append(("⌘ + zwei Finger vom rechten Rand", answer))
        parts.append(answer == "Ging auf" ? "Mitteilungszentrale öffnet sich trotz ⌘" : "Mitteilungszentrale bleibt zu")
    } else {
        lines.append(("⌘ + zwei Finger vom rechten Rand", "übersprungen"))
    }

    let names: [UInt32: String] = [18: "Drehen", 19: "Gestenbeginn", 20: "Gestenende", 22: "Scrollen",
                                   29: "Geste", 30: "Zoomen", 31: "Wischen", 32: "Smart-Zoom"]
    let counts = Box<[UInt32: Int]>([:])
    let tap = trusted ? Tap(location: .cgSessionEventTap, listenOnly: true, mask: mask(Array(names.keys))) { type, _ in
        counts.value[type.rawValue, default: 0] += 1
        return true
    } : nil
    if tap == nil {
        lines.append(("Gesten-Ereignisse im Abgriff", trusted ? "Abgriff nicht erstellbar" : "entfallen (keine Bedienungshilfen)"))
    } else {
        r.show("7 / 7", "Zoom-Geste", "Halte ⌘ und zieh zwei Finger auseinander und wieder zusammen, etwa drei Sekunden lang.")
        if await r.wait(timeout: 60, until: { commandHeld() && touch.fingers.count == 2 }) {
            await r.pause(3200)
            let seen = counts.value.sorted { $0.key < $1.key }
                .map { "\(names[$0.key] ?? "Typ \($0.key)") (\($0.key)): \($0.value)×" }.joined(separator: ", ")
            lines.append(("Gesten-Ereignisse im Abgriff", seen.isEmpty ? "keine gesehen" : seen))
            parts.append(seen.isEmpty ? "Abgriff sieht keine Gesten-Ereignisse" : "Abgriff sieht Gesten-Ereignisse")
        } else {
            lines.append(("Gesten-Ereignisse im Abgriff", "übersprungen"))
        }
        r.show("7 / 7", "Zoom-Geste", "⌘ loslassen.")
        _ = await r.wait(timeout: 15) { !commandHeld() }
    }
    tap?.stop()
    r.report.add("7 · Systemgesten bei gehaltener Sondertaste", verdict: parts.isEmpty ? "übersprungen" : parts.joined(separator: " · "), lines)
}
