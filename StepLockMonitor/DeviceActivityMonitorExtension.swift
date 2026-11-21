import DeviceActivity
import ManagedSettings

/// Runs in the background. When an unlock session's schedule ends, put the
/// shields back up, even if StepLock itself isn't open.
final class DeviceActivityMonitorExtension: DeviceActivityMonitor {
    private let store = ManagedSettingsStore()

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        guard activity == SharedBlocking.unlockActivity else { return }
        SharedBlocking.applyShields(SharedBlocking.loadSelection(), to: store)
    }
}
