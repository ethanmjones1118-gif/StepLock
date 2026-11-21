import DeviceActivity
import FamilyControls
import ManagedSettings
import SwiftUI

/// Owns the Screen Time shields and the timed unlock session.
///
/// Shields are applied whenever there is no active unlock session. In demo mode
/// (Simulator, or when FamilyControls authorization fails) every state change is
/// simulated in the UI and ManagedSettings is left untouched.
@MainActor
final class BlockingManager: ObservableObject {
    enum AuthState: Equatable {
        case notDetermined
        case approved
        case denied(String)
    }

    @Published private(set) var authState: AuthState = .notDetermined
    @Published private(set) var unlockEndDate: Date? {
        didSet { UserDefaults.standard.set(unlockEndDate, forKey: Keys.unlockEnd) }
    }
    @Published private(set) var unlockDuration: TimeInterval = 0 {
        didSet { UserDefaults.standard.set(unlockDuration, forKey: Keys.unlockDuration) }
    }
    @Published var selection: FamilyActivitySelection {
        didSet {
            persistSelection()
            syncShields()
        }
    }

    @AppStorage("demo_mode") var demoMode = false {
        willSet { objectWillChange.send() }
        didSet {
            if demoMode {
                activityCenter.stopMonitoring([SharedBlocking.unlockActivity])
                store.clearAllSettings()
            } else {
                syncShields()
            }
        }
    }
    @AppStorage("demo_mode_user_set") private var demoModeUserSet = false

    private let store = ManagedSettingsStore()
    private let activityCenter = DeviceActivityCenter()
    /// Fires once, when the unlock ends. The countdown on screen redraws itself
    /// (TimelineView), so nothing app-wide changes every second.
    private var expiryTimer: Timer?

    private enum Keys {
        static let unlockEnd = "unlock_end"
        static let unlockDuration = "unlock_duration"
    }

    init() {
        selection = SharedBlocking.loadSelection()
        SharedBlocking.saveSelection(selection) // copy older installs' selection into the App Group
        unlockEndDate = UserDefaults.standard.object(forKey: Keys.unlockEnd) as? Date
        unlockDuration = UserDefaults.standard.double(forKey: Keys.unlockDuration)
        switch AuthorizationCenter.shared.authorizationStatus {
        case .approved: authState = .approved
        case .denied: authState = .denied("Screen Time access was declined.")
        default: authState = .notDetermined
        }
        #if targetEnvironment(simulator)
        // The Screen Time picker and shields don't work in the Simulator.
        if !demoModeUserSet { demoMode = true }
        #endif
        if isUnlocked { scheduleExpiry() }
    }

    // MARK: Derived state

    var isUnlocked: Bool {
        guard let end = unlockEndDate else { return false }
        return end > Date()
    }

    func remainingSeconds(at date: Date) -> TimeInterval {
        guard let end = unlockEndDate else { return 0 }
        return max(0, end.timeIntervalSince(date))
    }

    func remainingFraction(at date: Date) -> Double {
        guard unlockDuration > 0 else { return 0 }
        return remainingSeconds(at: date) / unlockDuration
    }

    var isAuthorized: Bool { authState == .approved }
    var isEnforcing: Bool { isAuthorized && !demoMode }

    var blockedSummary: String {
        let apps = selection.applicationTokens.count
        let categories = selection.categoryTokens.count
        let sites = selection.webDomainTokens.count
        if apps + categories + sites == 0 {
            return "No apps chosen yet"
        }
        var parts: [String] = []
        if apps > 0 { parts.append("\(apps) app\(apps == 1 ? "" : "s")") }
        if categories > 0 { parts.append("\(categories) categor\(categories == 1 ? "y" : "ies")") }
        if sites > 0 { parts.append("\(sites) site\(sites == 1 ? "" : "s")") }
        return parts.joined(separator: " · ") + " blocked"
    }

    // MARK: Authorization

    /// Asks on first launch only; after a "Don't Allow" the user can retry from Settings or Apps.
    func requestAuthorizationIfNeeded() async {
        switch AuthorizationCenter.shared.authorizationStatus {
        case .notDetermined:
            await requestAuthorization()
        case .denied:
            if !demoModeUserSet { demoMode = true }
        default:
            authState = .approved
            syncShields()
        }
    }

    func requestAuthorization() async {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            authState = .approved
            #if !targetEnvironment(simulator)
            // Undo an automatic fallback to demo mode from an earlier refusal.
            if !demoModeUserSet { demoMode = false }
            #endif
        } catch {
            authState = .denied(error.localizedDescription)
            if !demoModeUserSet { demoMode = true }
        }
        syncShields()
    }

    func setDemoMode(_ enabled: Bool) {
        demoModeUserSet = true
        demoMode = enabled
    }

    // MARK: Unlock session

    func unlock(minutes: Int) {
        let duration = TimeInterval(minutes * 60)
        let end = Date().addingTimeInterval(duration)
        unlockDuration = duration
        unlockEndDate = end
        // Schedule the background re-lock before lifting shields, so there is never an
        // unlocked moment without one.
        if isEnforcing { scheduleRelock(at: end) }
        clearShields()
        scheduleExpiry()
        Haptics.notify(.success)
    }

    func relock() {
        activityCenter.stopMonitoring([SharedBlocking.unlockActivity])
        expiryTimer?.invalidate()
        expiryTimer = nil
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
            unlockEndDate = nil
            unlockDuration = 0
        }
        applyShields()
    }

    /// Call when returning to the foreground: expires sessions that ended in the background.
    func refresh() {
        if AuthorizationCenter.shared.authorizationStatus == .approved, authState != .approved { authState = .approved }
        if unlockEndDate != nil, !isUnlocked {
            relock()
        } else if isUnlocked {
            scheduleExpiry()
        } else {
            applyShields()
        }
    }

    /// Asks Screen Time to wake the StepLockMonitor extension when the unlock
    /// ends, so shields come back even if StepLock is closed.
    ///
    /// Screen Time schedules must span at least 15 minutes, so the interval is
    /// back-dated to start 20 minutes before `end`; only its end matters.
    private func scheduleRelock(at end: Date) {
        activityCenter.stopMonitoring([SharedBlocking.unlockActivity])
        let calendar = Calendar.current
        let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
        let schedule = DeviceActivitySchedule(
            intervalStart: calendar.dateComponents(parts, from: end.addingTimeInterval(-20 * 60)),
            intervalEnd: calendar.dateComponents(parts, from: end),
            repeats: false
        )
        do {
            try activityCenter.startMonitoring(SharedBlocking.unlockActivity, during: schedule)
        } catch {
            // The in-app timer still re-locks while StepLock is open.
            print("StepLock: couldn't schedule background re-lock: \(error)")
        }
    }

    private func scheduleExpiry() {
        expiryTimer?.invalidate()
        guard let end = unlockEndDate else { return }
        let timer = Timer(fire: end, interval: 0, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.expire() }
        }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        expiryTimer = timer
    }

    private func expire() {
        guard unlockEndDate != nil, !isUnlocked else { return }
        Haptics.notify(.warning)
        relock()
    }

    // MARK: ManagedSettings

    private func syncShields() {
        if isUnlocked, let end = unlockEndDate {
            // Enforcement may have just started mid-unlock (permission granted, demo mode off).
            if isEnforcing { scheduleRelock(at: end) }
            clearShields()
        } else {
            applyShields()
        }
    }

    private func applyShields() {
        guard isEnforcing else { return }
        SharedBlocking.applyShields(selection, to: store)
    }

    private func clearShields() {
        guard isEnforcing else { return }
        SharedBlocking.clearShields(in: store)
    }

    // MARK: Persistence

    private func persistSelection() {
        SharedBlocking.saveSelection(selection)
    }
}
