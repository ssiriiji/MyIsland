import Foundation
import IOKit.ps
import IslandCore

/// Reports the battery when macOS says it changed. There is no polling.
final class BatteryMonitor {
    var onChange: ((_ old: PowerStatus?, _ new: PowerStatus?) -> Void)?
    private var current: PowerStatus?
    private var source: CFRunLoopSource?

    func start() {
        guard source == nil else { return }
        let context = Unmanaged.passUnretained(self).toOpaque()
        source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let monitor = Unmanaged<BatteryMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.refresh() }
        }, context)?.takeRetainedValue()
        if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
        refresh()
    }

    func stop() {
        if let source { CFRunLoopSourceInvalidate(source) }
        source = nil
        current = nil
        onChange?(nil, nil)
    }

    private func refresh() {
        let new = Self.read()
        guard new != current else { return }
        let old = current
        current = new
        onChange?(old, new)
    }

    /// Nil on a Mac without a battery.
    static func read() -> PowerStatus? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in sources {
            guard let info = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue() as? [String: Any],
                  info[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let level = info[kIOPSCurrentCapacityKey] as? Int,
                  let max = info[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }
            return PowerStatus(percent: level * 100 / max,
                               isPluggedIn: info[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue,
                               isCharging: info[kIOPSIsChargingKey] as? Bool ?? false)
        }
        return nil
    }
}
