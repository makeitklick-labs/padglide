import AudioToolbox
import CoreAudio
import PadglideCore

/// Volume and mute of the default output device.
final class AudioControl: AudioControlling {
    var volume: Double? {
        guard let (device, address) = control(kAudioHardwareServiceDeviceProperty_VirtualMainVolume) else { return nil }
        return Self.read(device, address, initial: Float32(0)).map(Double.init)
    }

    func setVolume(_ value: Double) -> Bool {
        guard let (device, address) = control(kAudioHardwareServiceDeviceProperty_VirtualMainVolume) else { return false }
        return Self.write(device, address, value: Float32(min(max(value, 0), 1)))
    }

    var isMuted: Bool? {
        guard let (device, address) = control(kAudioDevicePropertyMute) else { return nil }
        return Self.read(device, address, initial: UInt32(0)).map { $0 != 0 }
    }

    func setMuted(_ muted: Bool) -> Bool {
        guard let (device, address) = control(kAudioDevicePropertyMute) else { return false }
        return Self.write(device, address, value: UInt32(muted ? 1 : 0))
    }

    /// The current output device and the address of the property, if the device lets it be changed.
    private func control(
        _ selector: AudioObjectPropertySelector
    ) -> (device: AudioObjectID, address: AudioObjectPropertyAddress)? {
        let system = AudioObjectID(kAudioObjectSystemObject)
        let defaultOutput = Self.address(kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal)
        guard let device = Self.read(system, defaultOutput, initial: AudioObjectID(kAudioObjectUnknown)),
              device != kAudioObjectUnknown else { return nil }
        var address = Self.address(selector, kAudioDevicePropertyScopeOutput)
        var isSettable: DarwinBoolean = false
        guard AudioObjectHasProperty(device, &address),
              AudioObjectIsPropertySettable(device, &address, &isSettable) == noErr, isSettable.boolValue else {
            return nil
        }
        return (device, address)
    }

    private static func address(
        _ selector: AudioObjectPropertySelector,
        _ scope: AudioObjectPropertyScope
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func read<Value: BitwiseCopyable>(
        _ object: AudioObjectID, _ address: AudioObjectPropertyAddress, initial: Value
    ) -> Value? {
        var address = address
        var value = initial
        var size = UInt32(MemoryLayout<Value>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    private static func write<Value: BitwiseCopyable>(
        _ object: AudioObjectID, _ address: AudioObjectPropertyAddress, value: Value
    ) -> Bool {
        var address = address
        var value = value
        return AudioObjectSetPropertyData(object, &address, 0, nil, UInt32(MemoryLayout<Value>.size), &value) == noErr
    }
}
