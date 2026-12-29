import AudioToolbox
import CoreAudio
import IslandCore

/// Reports the volume of the current output when macOS says it changed. There is no polling.
final class VolumeMonitor {
    /// `announces` is false when only the output changed.
    var onChange: ((_ status: VolumeStatus?, _ announces: Bool) -> Void)?
    private static let system = AudioObjectID(kAudioObjectSystemObject)
    private var outputListener: AudioObjectPropertyListenerBlock?
    private var volumeListener: AudioObjectPropertyListenerBlock?
    private var device = AudioObjectID(kAudioObjectUnknown)
    private var current: VolumeStatus?

    private static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeOutput)
        -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static let outputAddress = address(kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal)
    private static let volumeAddress = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
    private static let muteAddress = address(kAudioDevicePropertyMute)

    func start() {
        guard outputListener == nil else { return }
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            MainActor.assumeIsolated { self?.followOutput() }
        }
        var address = Self.outputAddress
        AudioObjectAddPropertyListenerBlock(Self.system, &address, .main, listener)
        outputListener = listener
        followOutput()
    }

    func stop() {
        guard let listener = outputListener else { return }
        var address = Self.outputAddress
        AudioObjectRemovePropertyListenerBlock(Self.system, &address, .main, listener)
        outputListener = nil
        leaveDevice()
        onChange?(nil, false)
    }

    /// Other speakers have a volume of their own. Switching to them is not a change worth showing.
    private func followOutput() {
        leaveDevice()
        device = Self.read(Self.outputAddress, of: Self.system, AudioObjectID(kAudioObjectUnknown)) ?? AudioObjectID(kAudioObjectUnknown)
        guard device != kAudioObjectUnknown else { return }
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        for var address in [Self.volumeAddress, Self.muteAddress] where AudioObjectHasProperty(device, &address) {
            AudioObjectAddPropertyListenerBlock(device, &address, .main, listener)
        }
        volumeListener = listener
        current = status
        onChange?(current, false)
    }

    private func leaveDevice() {
        if let listener = volumeListener {
            for var address in [Self.volumeAddress, Self.muteAddress] {
                AudioObjectRemovePropertyListenerBlock(device, &address, .main, listener)
            }
        }
        volumeListener = nil
        current = nil
    }

    private func refresh() {
        guard let new = status, new != current else { return }
        current = new
        onChange?(new, true)
    }

    /// - Parameter level: From 0 to 1.
    func set(_ level: Double) {
        write(Self.volumeAddress, Float32(min(max(level, 0), 1)))
        if current?.isMuted == true { write(Self.muteAddress, UInt32(0)) }
    }

    func toggleMute() {
        if let current { write(Self.muteAddress, UInt32(current.isMuted ? 0 : 1)) }
    }

    private func write<T: BitwiseCopyable>(_ address: AudioObjectPropertyAddress, _ value: T) {
        var address = address, value = value, canSet = DarwinBoolean(false)
        guard AudioObjectHasProperty(device, &address), AudioObjectIsPropertySettable(device, &address, &canSet) == noErr,
              canSet.boolValue else { return }
        AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<T>.size), &value)
    }

    /// Nil for an output without its own volume, such as many HDMI displays.
    private var status: VolumeStatus? {
        guard let level = Self.read(Self.volumeAddress, of: device, Float32(0)) else { return nil }
        let isMuted = Self.read(Self.muteAddress, of: device, UInt32(0)) ?? 0
        return VolumeStatus(level: Double(level), isMuted: isMuted != 0)
    }

    private static func read<T: BitwiseCopyable>(_ address: AudioObjectPropertyAddress, of object: AudioObjectID, _ initial: T) -> T? {
        var address = address, value = initial, size = UInt32(MemoryLayout<T>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }
}
