import CoreGraphics
import Foundation
import PadglideCore

/// Brightness of the built-in display and of the keyboard backlight, through Apple's private frameworks.
///
/// Whatever is missing on this Mac or in this version of macOS reads as `nil`.
final class BrightnessControl: BrightnessControlling {
    private let displayServices = DisplayServices()
    private let findBacklight: () -> KeyboardLight?
    private var foundBacklight: KeyboardLight?

    /// `findBacklight` stands in for the keyboard of this Mac in tests.
    init(findBacklight: @escaping () -> KeyboardLight? = { KeyboardBacklight() }) {
        self.findBacklight = findBacklight
    }

    var display: Double? {
        guard let display = Self.builtInDisplay else { return nil }
        return displayServices?.brightness(of: display).map(Double.init)
    }

    func setDisplay(_ value: Double) -> Bool {
        guard let displayServices, let display = Self.builtInDisplay else { return false }
        return displayServices.setBrightness(Float(min(max(value, 0), 1)), of: display)
    }

    var keyboard: Double? { backlight?.brightness.map(Double.init) }

    /// `false` while macOS keeps the backlight dark by itself, as it does with the lid closed.
    ///
    /// macOS reports the backlight as suppressed whenever it is dark, also when it is only set to 0, so that says
    /// nothing before setting. Setting reports success either way. Only afterwards do the two differ: a backlight
    /// that macOS keeps dark is still suppressed, one that was merely off is not.
    func setKeyboard(_ value: Double) -> Bool {
        guard let backlight else { return false }
        let level = Float(min(max(value, 0), 1))
        guard backlight.setBrightness(level) else { return false }
        return level <= 0 || !backlight.isSuppressed
    }

    /// Looks again as long as there is none, because a keyboard may appear later.
    private var backlight: KeyboardLight? {
        if foundBacklight == nil { foundBacklight = findBacklight() }
        return foundBacklight
    }

    private static var builtInDisplay: CGDirectDisplayID? {
        var displays = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(UInt32(displays.count), &displays, &count) == .success else { return nil }
        return displays.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 }
    }
}

private struct DisplayServices {
    private typealias Get = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Set = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private let get: Get
    private let set: Set

    init?() {
        let path = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
        guard let library = dlopen(path, RTLD_NOW),
              let get = dlsym(library, "DisplayServicesGetBrightness"),
              let set = dlsym(library, "DisplayServicesSetBrightness") else { return nil }
        self.get = unsafeBitCast(get, to: Get.self)
        self.set = unsafeBitCast(set, to: Set.self)
    }

    func brightness(of display: CGDirectDisplayID) -> Float? {
        var value: Float = -1
        return get(display, &value) == 0 && value >= 0 ? value : nil
    }

    func setBrightness(_ value: Float, of display: CGDirectDisplayID) -> Bool {
        set(display, value) == 0
    }
}

/// The backlight of one keyboard. Values go from 0 to 1.
protocol KeyboardLight {
    var brightness: Float? { get }
    var isSuppressed: Bool { get }
    func setBrightness(_ value: Float) -> Bool
}

private struct KeyboardBacklight: KeyboardLight {
    private typealias Get = @convention(c) (AnyObject, Selector, UInt64) -> Float
    private typealias Set = @convention(c) (AnyObject, Selector, Float, UInt64) -> Bool
    private typealias Ask = @convention(c) (AnyObject, Selector, UInt64) -> Bool

    private static let getter = NSSelectorFromString("brightnessForKeyboard:")
    private static let setter = NSSelectorFromString("setBrightness:forKeyboard:")
    private static let suppression = NSSelectorFromString("isBacklightSuppressedOnKeyboard:")
    private static let lister = NSSelectorFromString("copyKeyboardBacklightIDs")

    private let client: NSObject
    private let keyboard: UInt64

    /// `nil` if no keyboard has a backlight.
    init?() {
        let path = "/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness"
        guard dlopen(path, RTLD_NOW) != nil,
              let type = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else { return nil }
        let client = type.init()
        guard [Self.getter, Self.setter, Self.lister].allSatisfy(client.responds(to:)),
              let keyboards = client.perform(Self.lister)?.takeRetainedValue() as? [NSNumber],
              let keyboard = keyboards.first else { return nil }
        self.client = client
        self.keyboard = keyboard.uint64Value
    }

    var brightness: Float? {
        let value = unsafeBitCast(client.method(for: Self.getter), to: Get.self)(client, Self.getter, keyboard)
        return value >= 0 ? value : nil
    }

    var isSuppressed: Bool {
        guard client.responds(to: Self.suppression) else { return false }
        return unsafeBitCast(client.method(for: Self.suppression), to: Ask.self)(client, Self.suppression, keyboard)
    }

    func setBrightness(_ value: Float) -> Bool {
        unsafeBitCast(client.method(for: Self.setter), to: Set.self)(client, Self.setter, value, keyboard)
    }
}
