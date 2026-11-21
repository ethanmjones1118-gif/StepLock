import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

/// State and helpers shared by the app and the StepLockMonitor extension.
/// Both read the blocked-apps selection from the App Group so the extension
/// can put shields back up while StepLock isn't running.
enum SharedBlocking {
    static let appGroup = "group.com.ethanjones.StepLock"
    static let unlockActivity = DeviceActivityName("com.ethanjones.StepLock.unlock")

    private static let selectionKey = "blocked_selection"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroup) ?? .standard
    }

    static func loadSelection() -> FamilyActivitySelection {
        let data = defaults.data(forKey: selectionKey)
            ?? UserDefaults.standard.data(forKey: selectionKey) // pre-App Group installs
        guard let data, let selection = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) else {
            return FamilyActivitySelection()
        }
        return selection
    }

    static func saveSelection(_ selection: FamilyActivitySelection) {
        guard let data = try? JSONEncoder().encode(selection) else { return }
        defaults.set(data, forKey: selectionKey)
    }

    static func applyShields(_ selection: FamilyActivitySelection, to store: ManagedSettingsStore) {
        let apps = selection.applicationTokens
        let categories = selection.categoryTokens
        let domains = selection.webDomainTokens
        store.shield.applications = apps.isEmpty ? nil : apps
        store.shield.applicationCategories = categories.isEmpty ? nil : .specific(categories)
        store.shield.webDomains = domains.isEmpty ? nil : domains
    }

    static func clearShields(in store: ManagedSettingsStore) {
        store.shield.applications = nil
        store.shield.applicationCategories = nil
        store.shield.webDomains = nil
    }
}
