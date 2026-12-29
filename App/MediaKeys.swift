import AppKit
import IslandCore

/// Takes the volume and brightness keys before macOS does, so only the island shows them.
/// It needs the Accessibility permission, but asks only for system events, so it never sees what is typed.
final class MediaKeys {
    /// Returns false to leave the key to macOS.
    var onKey: ((_ key: MediaKey, _ isFine: Bool) -> Bool)?
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var waitTask: Task<Void, Never>?
    /// Keys taken on the way down, whose way up must be taken too.
    private var taken: Set<MediaKey> = []

    static var isAllowed: Bool { AXIsProcessTrusted() }

    var isOn = false {
        didSet {
            guard isOn != oldValue else { return }
            waitTask?.cancel()
            if isOn { start() } else { stop() }
        }
    }

    /// Shows the system's question. Its answer isn't announced, so `start` looks again for a while.
    static func askForAccess() {
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    private func start() {
        if listen() { return }
        waitTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3), tolerance: .seconds(1))
                guard !Task.isCancelled, let self, !self.listen() else { return }
            }
        }
    }

    private func listen() -> Bool {
        guard tap == nil else { return true }
        guard Self.isAllowed else { return false }
        let systemDefined = CGEventMask(1) << NSEvent.EventType.systemDefined.rawValue
        // Lives as long as the app, so the callback may point at it without keeping it.
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: systemDefined, callback: { _, type, event, context in
            guard let context else { return Unmanaged.passUnretained(event) }
            let address = UInt(bitPattern: context)
            nonisolated(unsafe) let event = event
            let isTaken = MainActor.assumeIsolated {
                guard let pointer = UnsafeRawPointer(bitPattern: address) else { return false }
                return Unmanaged<MediaKeys>.fromOpaque(pointer).takeUnretainedValue().takes(type, event)
            }
            return isTaken ? nil : Unmanaged.passUnretained(event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else { return false }
        source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        return true
    }

    private func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        (tap, source, taken) = (nil, nil, [])
    }

    private func takes(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        // Subtype 8 is for the special keys.
        guard let event = NSEvent(cgEvent: event), event.type == .systemDefined, event.subtype.rawValue == 8,
              let (key, isDown) = MediaKey.read(event.data1) else { return false }
        guard isDown else { return taken.remove(key) != nil }
        let modifiers = event.modifierFlags.intersection([.shift, .option, .command, .control])
        // ⌥ alone opens System Settings, and the lock screen covers the island.
        guard modifiers.isEmpty || modifiers == [.shift, .option], !Self.isLocked, onKey?(key, !modifiers.isEmpty) == true else { return false }
        taken.insert(key)
        return true
    }

    private static var isLocked: Bool {
        (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool ?? false
    }
}
