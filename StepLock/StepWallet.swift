import CoreMotion
import SwiftUI

/// Converts today's steps into spendable screen-time minutes.
///
/// availableMinutes = (todaySteps / 100) + bonusMinutes - spentMinutes
/// All persisted counters reset automatically when the calendar day changes.
@MainActor
final class StepWallet: ObservableObject {
    static let stepsPerMinute = 100
    static let dailyStepGoal = 10_000
    static let touchGrassBonusMinutes = 15
    static let demoBoostSteps = 500

    @Published private(set) var pedometerSteps = 0
    @Published private(set) var pedometerAvailable = CMPedometer.isStepCountingAvailable()
    @Published private(set) var motionDenied = false

    @AppStorage("wallet_day") private var walletDay = "" { willSet { objectWillChange.send() } }
    @AppStorage("spentMinutes") private(set) var spentMinutes = 0 { willSet { objectWillChange.send() } }
    @AppStorage("bonusMinutes") private(set) var bonusMinutes = 0 { willSet { objectWillChange.send() } }
    @AppStorage("demoBoostSteps") private(set) var boostSteps = 0 { willSet { objectWillChange.send() } }
    @AppStorage("touchGrassClaimedDay") private var touchGrassClaimedDay = "" { willSet { objectWillChange.send() } }
    @AppStorage("challengeRerollDay") private var challengeRerollDay = "" { willSet { objectWillChange.send() } }
    @AppStorage("challengeRerollCount") private var challengeRerollCount = 0 { willSet { objectWillChange.send() } }

    private let pedometer = CMPedometer()
    private var trackedDayStart: Date?
    private var midnightTimer: Timer?

    // MARK: Derived values

    var todaySteps: Int { pedometerSteps + boostSteps }
    var earnedMinutes: Int { todaySteps / Self.stepsPerMinute }
    var availableMinutes: Int { max(0, earnedMinutes + bonusMinutes - spentMinutes) }
    var goalProgress: Double { Double(todaySteps) / Double(Self.dailyStepGoal) }
    var nextMinuteProgress: Double { Double(todaySteps % Self.stepsPerMinute) / Double(Self.stepsPerMinute) }
    var stepsToNextMinute: Int { Self.stepsPerMinute - todaySteps % Self.stepsPerMinute }
    var touchGrassClaimedToday: Bool {
        !TestingMode.enabled && touchGrassClaimedDay == Self.dayKey(for: Date())
    }
    var challengeRerolledToday: Bool {
        !TestingMode.enabled && challengeRerollDay == Self.dayKey(for: Date())
    }
    var todayChallenge: Challenge {
        let swaps = challengeRerollDay == Self.dayKey(for: Date()) ? max(challengeRerollCount, 1) : 0
        return Challenge.forDay(Date(), swaps: swaps)
    }

    func stepsNeeded(forMinutes minutes: Int) -> Int {
        let missingMinutes = max(0, minutes - availableMinutes)
        guard missingMinutes > 0 else { return 0 }
        return (missingMinutes - 1) * Self.stepsPerMinute + stepsToNextMinute
    }

    // MARK: Pedometer

    func start() {
        rolloverIfNeeded()
        let dayStart = Calendar.current.startOfDay(for: Date())
        trackedDayStart = dayStart
        scheduleMidnightRefresh()

        guard CMPedometer.isStepCountingAvailable() else {
            pedometerAvailable = false
            return
        }
        pedometerAvailable = true
        pedometer.stopUpdates()

        pedometer.queryPedometerData(from: dayStart, to: Date()) { [weak self] data, error in
            let steps = data?.numberOfSteps.intValue
            let denied = Self.isAuthorizationError(error)
            Task { @MainActor in self?.receive(steps: steps, denied: denied, dayStart: dayStart) }
        }

        // Updates report the cumulative count since `dayStart`.
        pedometer.startUpdates(from: dayStart) { [weak self] data, error in
            let steps = data?.numberOfSteps.intValue
            let denied = Self.isAuthorizationError(error)
            Task { @MainActor in self?.receive(steps: steps, denied: denied, dayStart: dayStart) }
        }
    }

    /// Call when the app becomes active: handles midnight rollover and re-reads today's steps.
    func refresh() {
        start()
    }

    /// Resets the day at midnight even if no steps arrive (phone lying still with the app open).
    private func scheduleMidnightRefresh() {
        midnightTimer?.invalidate()
        guard let midnight = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date())) else { return }
        let timer = Timer(fire: midnight.addingTimeInterval(1), interval: 0, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.start() }
        }
        RunLoop.main.add(timer, forMode: .common)
        midnightTimer = timer
    }

    private func receive(steps: Int?, denied: Bool, dayStart: Date) {
        guard dayStart == trackedDayStart else { return }
        // Crossed midnight with the app open: start counting the new day.
        guard Calendar.current.startOfDay(for: Date()) == dayStart else {
            start()
            return
        }
        if denied, !motionDenied { motionDenied = true }
        guard let steps else { return }
        if motionDenied { motionDenied = false }
        guard steps > pedometerSteps else { return }
        // Steps arrive every second or two while walking. Animate only when a new minute
        // is earned; otherwise update quietly so the app isn't redrawing nonstop.
        let minuteBefore = earnedMinutes
        let newMinute = (steps + boostSteps) / Self.stepsPerMinute != minuteBefore
        if newMinute {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { pedometerSteps = steps }
        } else {
            pedometerSteps = steps
        }
    }

    nonisolated private static func isAuthorizationError(_ error: Error?) -> Bool {
        guard let error = error as NSError?, error.domain == CMErrorDomain else { return false }
        return error.code == Int(CMErrorMotionActivityNotAuthorized.rawValue)
    }

    // MARK: Wallet actions

    /// Deducts minutes from the wallet. Returns false if there aren't enough.
    @discardableResult
    func spend(minutes: Int) -> Bool {
        rolloverIfNeeded()
        guard minutes > 0, availableMinutes >= minutes else { return false }
        spentMinutes += minutes
        return true
    }

    func claimTouchGrassBonus() {
        rolloverIfNeeded()
        guard !touchGrassClaimedToday else { return }
        bonusMinutes += Self.touchGrassBonusMinutes
        touchGrassClaimedDay = Self.dayKey(for: Date())
    }

    /// Swaps today's challenge for another one. Allowed once a day, before the bonus is claimed.
    func rerollChallenge() {
        guard !challengeRerolledToday, !touchGrassClaimedToday else { return }
        let today = Self.dayKey(for: Date())
        // A swap made before swap counts existed is stored as day-only, so count it as one.
        challengeRerollCount = challengeRerollDay == today ? max(challengeRerollCount, 1) + 1 : 1
        challengeRerollDay = today
    }

    func addDemoBoost() {
        rolloverIfNeeded()
        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
            boostSteps += Self.demoBoostSteps
        }
    }

    func resetToday() {
        spentMinutes = 0
        bonusMinutes = 0
        boostSteps = 0
        touchGrassClaimedDay = ""
        challengeRerollDay = ""
        challengeRerollCount = 0
    }

    private func rolloverIfNeeded() {
        let today = Self.dayKey(for: Date())
        guard walletDay != today else { return }
        objectWillChange.send()
        walletDay = today
        spentMinutes = 0
        bonusMinutes = 0
        boostSteps = 0
        pedometerSteps = 0
    }

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar.current
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static func dayKey(for date: Date) -> String {
        dayFormatter.string(from: date)
    }
}
