import AppKit
import CoreAudio
import IslandCore

/// Looks every few seconds whether an app uses the microphone or the screen is being recorded. macOS announces neither.
final class ActivityMonitor {
    /// The name of the app, empty when it isn't known, or nil when no app listens.
    var onMicrophone: ((String?) -> Void)?
    var onRecording: ((Date?) -> Void)?
    private var timer: Timer?
    private var watchesMicrophone = false, watchesScreen = false
    private var screen = ScreenWatch()
    private var microphone: String?

    func use(microphone: Bool, screen: Bool) {
        guard microphone != watchesMicrophone || screen != watchesScreen else { return }
        (watchesMicrophone, watchesScreen) = (microphone, screen)
        timer?.invalidate()
        timer = nil
        look()
        guard microphone || screen else { return }
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.look() } }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func look() {
        let app = watchesMicrophone ? Self.listeningApp : nil
        if app != microphone {
            microphone = app
            onMicrophone?(app)
        }
        if screen.look(isWatched: watchesScreen && Self.isScreenWatched, at: .now) { onRecording?(screen.since) }
    }

    /// A private SkyLight function that only answers yes or no. There is no public way to know. Also true while the screen is shared.
    private static let isWatched: (@convention(c) () -> Bool)? = {
        guard let library = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
              let function = dlsym(library, "SLSIsScreenWatcherPresent") else { return nil }
        return unsafeBitCast(function, to: (@convention(c) () -> Bool).self)
    }()

    private static var isScreenWatched: Bool { isWatched?() ?? false }

    // MARK: Microphone. Only who listens is read, never the sound, so it needs no permission.

    private static var listeningApp: String? {
        for process in processes where number(kAudioProcessPropertyIsRunningInput, of: process) == 1 {
            guard let id = MicrophoneUse.app(ofProcess: text(kAudioProcessPropertyBundleID, of: process)), id != Bundle.main.bundleIdentifier else { continue }
            return NSRunningApplication.runningApplications(withBundleIdentifier: id).first?.localizedName ?? ""
        }
        return nil
    }

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    }

    private static var processes: [AudioObjectID] {
        let system = AudioObjectID(kAudioObjectSystemObject), unit = MemoryLayout<AudioObjectID>.size
        var address = address(kAudioHardwarePropertyProcessObjectList), size = UInt32(0)
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return [] }
        var found = [AudioObjectID](repeating: 0, count: Int(size) / unit)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &found) == noErr else { return [] }
        return Array(found.prefix(Int(size) / unit))
    }

    private static func number(_ selector: AudioObjectPropertySelector, of object: AudioObjectID) -> UInt32 {
        var address = address(selector), value = UInt32(0), size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr ? value : 0
    }

    private static func text(_ selector: AudioObjectPropertySelector, of object: AudioObjectID) -> String {
        var address = address(selector), value: Unmanaged<CFString>?, size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr else { return "" }
        return value?.takeRetainedValue() as String? ?? ""
    }
}
