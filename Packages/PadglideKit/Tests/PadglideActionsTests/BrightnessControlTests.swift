import Testing
@testable import PadglideActions

/// The keyboard backlight as measured on a MacBook: macOS reports it as suppressed whenever it is dark, also when
/// it is only set to 0. `isHeldOff` is the case in which macOS keeps it dark by itself and ignores what is set.
private final class FakeKeyboardLight: KeyboardLight {
    var isHeldOff = false
    private var value: Float

    init(_ value: Float) { self.value = value }

    var brightness: Float? { isHeldOff ? 0 : value }
    var isSuppressed: Bool { isHeldOff || value <= 0 }

    func setBrightness(_ value: Float) -> Bool {
        if !isHeldOff { self.value = value }
        return true
    }
}

struct BrightnessControlTests {
    @Test func keyboardLightComesOnFromOff() {
        let control = BrightnessControl { FakeKeyboardLight(0) }

        #expect(control.setKeyboard(0.3))
        #expect(control.keyboard == Double(Float(0.3)))
    }

    @Test func keyboardLightGoesOff() {
        let control = BrightnessControl { FakeKeyboardLight(0.5) }

        #expect(control.setKeyboard(0))
        #expect(control.keyboard == 0)
    }

    @Test func keyboardLightHeldOffByMacOSIsNotAvailable() {
        let light = FakeKeyboardLight(0.5)
        light.isHeldOff = true
        let control = BrightnessControl { light }

        #expect(!control.setKeyboard(0.3))
    }

    /// Turning it to 0 is what macOS does anyway, so it counts as done.
    @Test func keyboardLightHeldOffByMacOSCanBeSetToOff() {
        let light = FakeKeyboardLight(0.5)
        light.isHeldOff = true
        let control = BrightnessControl { light }

        #expect(control.setKeyboard(0))
    }
}
