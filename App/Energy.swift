import Foundation
import IslandCore
import SwiftUI

/// Whether to save power now, from the setting and the Mac's own Low Power Mode.
@Observable
final class Energy {
    static let shared = Energy()
    private(set) var isSaving = false
    @ObservationIgnored var onChange: () -> Void = {}

    private init() {
        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        update()
    }

    func update() {
        let mode = UserDefaults.standard.string(forKey: SettingsKey.powerMode).flatMap(PowerMode.init) ?? .automatic
        let saves = mode.saves(isLowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled)
        guard saves != isSaving else { return }
        isSaving = saves
        onChange()
    }
}

extension EnvironmentValues {
    /// Things that move all the time stand still.
    @Entry var savesPower = false
}

extension AnyTransition {
    /// Between pages and sizes. Only a fade, because blurring or scaling here took up to half of
    /// the CPU time of opening the island.
    static let page = AnyTransition.opacity
}
