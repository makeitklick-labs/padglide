import AppKit
import CMultitouch

// MARK: - Finger

struct TouchPoint {
    let id: Int32
    let x: Float
    let y: Float
    let state: Int32
}

/// Liest die Fingerlage über MultitouchSupport. Nur auf dem Hauptthread benutzen.
final class TouchMonitor {
    static let shared = TouchMonitor()

    private(set) var devices: [MTDeviceRef] = []
    private(set) var touches: [TouchPoint] = []
    private(set) var frames = 0
    private(set) var framesWithContact = 0
    private(set) var maxFingers = 0
    private(set) var statesSeen: [Int32: Int] = [:]
    /// Summe der Wege des ersten Fingers, in Anteilen der Trackpad-Fläche.
    private(set) var travel: Float = 0
    private var last: TouchPoint?

    /// Finger, die aufliegen. Die Zustandsnummern sind je nach Quelle um eins versetzt
    /// beschrieben, deshalb zählt der Bereich 3…5 (aufsetzen, aufliegen, abheben).
    var fingers: [TouchPoint] { touches.filter { (3...5).contains($0.state) } }

    func deviceSummaries() -> [String] {
        let list = MTDeviceCreateList().takeRetainedValue() as [AnyObject]
        return list.map { item in
            let device = Unmanaged.passUnretained(item).toOpaque()
            var w: Int32 = 0, h: Int32 = 0
            _ = MTDeviceGetSensorSurfaceDimensions(device, &w, &h)
            return "\(MTDeviceIsBuiltIn(device) ? "eingebaut" : "extern"), Fläche \(w)×\(h)"
        }
    }

    func start() {
        guard devices.isEmpty else { return }
        let list = MTDeviceCreateList().takeRetainedValue() as [AnyObject]
        // Die Geräte bleiben über die Laufzeit des Programms bestehen.
        devices = list.map { Unmanaged.passRetained($0).toOpaque() }
        for device in devices {
            MTRegisterContactFrameCallback(device, mtCallback)
            MTDeviceStart(device, 0)
        }
    }

    func stop() {
        for device in devices {
            MTUnregisterContactFrameCallback(device, mtCallback)
            MTDeviceStop(device)
        }
        devices = []
    }

    func resetTravel() {
        travel = 0
        last = fingers.first
    }

    fileprivate func ingest(_ points: [TouchPoint]) {
        frames += 1
        touches = points
        for p in points { statesSeen[p.state, default: 0] += 1 }
        let down = fingers
        if !down.isEmpty { framesWithContact += 1 }
        maxFingers = max(maxFingers, down.count)
        if let first = down.first {
            if let l = last, l.id == first.id {
                travel += hypotf(first.x - l.x, first.y - l.y)
            }
            last = first
        } else {
            last = nil
        }
    }
}

private let mtCallback: MTContactCallbackFunction = { _, touches, count, _, _ in
    var points: [TouchPoint] = []
    if let touches, count > 0 {
        for i in 0..<Int(count) {
            let t = touches[i]
            points.append(TouchPoint(id: t.pathIndex, x: t.normalized.position.x, y: t.normalized.position.y, state: t.state))
        }
    }
    DispatchQueue.main.async { TouchMonitor.shared.ingest(points) }
    return 0
}

// MARK: - Ereignis-Abgriff

/// Dünne Hülle um CGEventTap. Der Handler gibt zurück, ob das Ereignis durchgelassen wird.
final class Tap {
    typealias Handler = (CGEventType, CGEvent) -> Bool

    private var port: CFMachPort?
    private var source: CFRunLoopSource?
    private let handler: Handler

    init?(location: CGEventTapLocation, place: CGEventTapPlacement = .headInsertEventTap,
          listenOnly: Bool, mask: CGEventMask, handler: @escaping Handler) {
        self.handler = handler
        let callback: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let tap = Unmanaged<Tap>.fromOpaque(refcon).takeUnretainedValue()
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                if let port = tap.port { CGEvent.tapEnable(tap: port, enable: true) }
                return Unmanaged.passUnretained(event)
            }
            return tap.handler(type, event) ? Unmanaged.passUnretained(event) : nil
        }
        guard let port = CGEvent.tapCreate(tap: location, place: place,
                                           options: listenOnly ? .listenOnly : .defaultTap,
                                           eventsOfInterest: mask, callback: callback,
                                           userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return nil }
        self.port = port
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
    }

    func stop() {
        guard let port else { return }
        CGEvent.tapEnable(tap: port, enable: false)
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        CFMachPortInvalidate(port)
        self.port = nil
        self.source = nil
    }
}

func mask(_ types: [UInt32]) -> CGEventMask {
    types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << CGEventMask($1)) }
}

// MARK: - Zustand

func commandHeld() -> Bool { CGEventSource.flagsState(.combinedSessionState).contains(.maskCommand) }
func cursorLocation() -> CGPoint { CGEvent(source: nil)?.location ?? .zero }

func describe(_ flags: CGEventFlags) -> String {
    var parts: [String] = []
    if flags.contains(.maskCommand) { parts.append("⌘") }
    if flags.contains(.maskControl) { parts.append("⌃") }
    if flags.contains(.maskAlternate) { parts.append("⌥") }
    if flags.contains(.maskShift) { parts.append("⇧") }
    if flags.contains(.maskSecondaryFn) { parts.append("fn") }
    if flags.contains(.maskNumericPad) { parts.append("Ziffernblock") }
    return parts.isEmpty ? "keine" : parts.joined(separator: " ")
}

// MARK: - Tastendruck

let markerValue: Int64 = 0x5041_4447  // „PADG“, kennzeichnet eigene Ereignisse
let keyF18: CGKeyCode = 79
let keyLeftArrow: CGKeyCode = 123
let keyRightArrow: CGKeyCode = 124
let keyLeftCommand: CGKeyCode = 55
let keyRightCommand: CGKeyCode = 54

func postKey(_ key: CGKeyCode, flags: CGEventFlags, source state: CGEventSourceStateID,
             tap: CGEventTapLocation = .cghidEventTap, down: Bool = true, up: Bool = true) {
    let source = CGEventSource(stateID: state)
    for isDown in [true, false] where (isDown && down) || (!isDown && up) {
        guard let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: isDown) else { continue }
        event.flags = flags
        event.setIntegerValueField(.eventSourceUserData, value: markerValue)
        event.post(tap: tap)
    }
}

// MARK: - Helligkeit

private let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2)

struct BrightnessProbe {
    var lines: [(String, String)] = []

    mutating func display() {
        guard dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW) != nil else {
            lines.append(("DisplayServices", "Framework nicht ladbar")); return
        }
        typealias Get = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
        typealias Set = @convention(c) (CGDirectDisplayID, Float) -> Int32
        guard let g = dlsym(rtldDefault, "DisplayServicesGetBrightness"),
              let s = dlsym(rtldDefault, "DisplayServicesSetBrightness") else {
            lines.append(("DisplayServices", "Funktionen nicht gefunden")); return
        }
        let get = unsafeBitCast(g, to: Get.self), set = unsafeBitCast(s, to: Set.self)
        let display = CGMainDisplayID()
        lines.append(("Hauptdisplay eingebaut", CGDisplayIsBuiltin(display) != 0 ? "ja" : "nein"))
        var before: Float = -1
        let getResult = get(display, &before)
        lines.append(("DisplayServicesGetBrightness", "Rückgabe \(getResult), Wert \(before)"))
        guard getResult == 0, before >= 0 else { return }
        let target = before > 0.5 ? before - 0.1 : before + 0.1
        let setResult = set(display, target)
        usleep(300_000)
        var after: Float = -1
        _ = get(display, &after)
        _ = set(display, before)
        let ok = setResult == 0 && abs(after - target) < 0.03
        lines.append(("DisplayServicesSetBrightness", "Rückgabe \(setResult), gesetzt \(target), gelesen \(after) → \(ok ? "funktioniert" : "funktioniert nicht")"))
    }

    mutating func keyboard() {
        guard dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW) != nil,
              let cls = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else {
            lines.append(("KeyboardBrightnessClient", "Klasse nicht gefunden")); return
        }
        let client = cls.init()
        let getSel = NSSelectorFromString("brightnessForKeyboard:")
        let setSel = NSSelectorFromString("setBrightness:forKeyboard:")
        let idsSel = NSSelectorFromString("copyKeyboardBacklightIDs")
        guard client.responds(to: getSel), client.responds(to: setSel) else {
            lines.append(("KeyboardBrightnessClient", "Methoden nicht vorhanden")); return
        }
        var keyboard: UInt64 = 1
        if client.responds(to: idsSel),
           let ids = client.perform(idsSel)?.takeRetainedValue() as? [NSNumber] {
            lines.append(("Tastatur-Kennungen", ids.map(\.stringValue).joined(separator: ", ")))
            if let first = ids.first { keyboard = first.uint64Value }
        }
        typealias Get = @convention(c) (AnyObject, Selector, UInt64) -> Float
        typealias Set = @convention(c) (AnyObject, Selector, Float, UInt64) -> Bool
        let get = unsafeBitCast(client.method(for: getSel), to: Get.self)
        let set = unsafeBitCast(client.method(for: setSel), to: Set.self)
        let before = get(client, getSel, keyboard)
        let target: Float = before > 0.5 ? before - 0.3 : before + 0.3
        let setResult = set(client, setSel, target, keyboard)
        usleep(400_000)
        let after = get(client, getSel, keyboard)
        _ = set(client, setSel, before, keyboard)
        let ok = setResult && abs(after - target) < 0.05
        lines.append(("KeyboardBrightnessClient", "vorher \(before), gesetzt \(target), gelesen \(after) → \(ok ? "funktioniert" : "funktioniert nicht")"))
    }
}

// MARK: - Mission Control

func coreDockNotify(_ name: String) -> Bool {
    typealias Send = @convention(c) (CFString, Int32) -> Void
    guard let symbol = dlsym(rtldDefault, "CoreDockSendNotification") else { return false }
    unsafeBitCast(symbol, to: Send.self)(name as CFString, 0)
    return true
}

func runMissionControl(argument: String?) -> Bool {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/System/Applications/Mission Control.app/Contents/MacOS/Mission Control")
    if let argument { process.arguments = [argument] }
    do { try process.run(); return true } catch { return false }
}

/// Liest ein in den Systemeinstellungen hinterlegtes Tastenkürzel. Fehlt der Eintrag, gilt der Standard.
func symbolicHotKey(_ id: Int, fallbackKey: CGKeyCode, fallbackFlags: CGEventFlags) -> (key: CGKeyCode, flags: CGEventFlags, enabled: Bool, source: String) {
    guard let all = UserDefaults(suiteName: "com.apple.symbolichotkeys")?.dictionary(forKey: "AppleSymbolicHotKeys"),
          let entry = all[String(id)] as? [String: Any] else {
        return (fallbackKey, fallbackFlags, true, "Standard (kein Eintrag)")
    }
    let enabled = (entry["enabled"] as? NSNumber)?.boolValue ?? true
    guard let value = entry["value"] as? [String: Any],
          let parameters = value["parameters"] as? [NSNumber], parameters.count >= 3 else {
        return (fallbackKey, fallbackFlags, enabled, "Standard (Eintrag ohne Werte)")
    }
    return (CGKeyCode(parameters[1].uint16Value), CGEventFlags(rawValue: parameters[2].uint64Value), enabled, "aus den Systemeinstellungen")
}

// MARK: - Haptik

func hapticViaAppKit() {
    NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
}

final class Actuator {
    private var ref: CFTypeRef?

    init?(device: MTDeviceRef) {
        var id: UInt64 = 0
        guard MTDeviceGetDeviceID(device, &id) == 0 else { return nil }
        guard let actuator = MTActuatorCreateFromDeviceID(id)?.takeRetainedValue() else { return nil }
        guard MTActuatorOpen(actuator) == 0 else { return nil }
        ref = actuator
    }

    func tick() -> Int32 {
        guard let ref else { return -1 }
        return MTActuatorActuate(ref, 3, 0, 0, 0)
    }

    deinit { if let ref { _ = MTActuatorClose(ref) } }
}
