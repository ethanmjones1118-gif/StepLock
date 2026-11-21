import SwiftUI

/// The Outside tab's photo check. Lives for the whole app session, so a check that is
/// running, and its result, survive switching tabs, and only one check can run at a time.
@MainActor
final class TouchGrassModel: ObservableObject {
    @Published private(set) var verifying = false
    @Published private(set) var verdict: TouchGrassVerdict?
    @Published private(set) var photo: UIImage?

    /// The day the current photo and verdict belong to; they are hidden after midnight.
    private var resultDay = Calendar.current.startOfDay(for: Date())

    var hasResultForToday: Bool { resultDay == Calendar.current.startOfDay(for: Date()) }
    var todayVerdict: TouchGrassVerdict? { hasResultForToday ? verdict : nil }
    var todayPhoto: UIImage? { hasResultForToday ? photo : nil }

    func clear() {
        verdict = nil
        photo = nil
    }

    /// Shows the loading state at once, then loads the photo with `load`, shrinks it off the
    /// main thread (so the spinner never stutters), and sends it to the server.
    func verify(wallet: StepWallet, router: AppRouter, load: @escaping @Sendable () async -> UIImage?) {
        guard !verifying, !wallet.touchGrassClaimedToday else { return }
        let challenge = wallet.todayChallenge
        withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
            resultDay = Calendar.current.startOfDay(for: Date())
            photo = nil
            verdict = nil
            verifying = true
        }
        Task {
            defer { withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { verifying = false } }

            let prepared = await Task.detached(priority: .userInitiated) { () -> PreparedPhoto? in
                guard let image = await load() else { return nil }
                return PreparedPhoto(image)
            }.value
            guard let prepared else {
                Haptics.notify(.error)
                router.show(.failure, "Couldn't open that photo", "Try a JPEG, PNG or HEIC image.")
                return
            }
            withAnimation(.easeOut(duration: 0.35)) { photo = prepared.preview }

            do {
                let result = try await TouchGrassService.verify(jpeg: prepared.jpeg, challenge: challenge)
                // Ignore a result for a challenge that is no longer today's (day changed meanwhile).
                guard challenge == wallet.todayChallenge else { return }
                withAnimation(.spring(response: 0.6, dampingFraction: 0.75)) {
                    verdict = result
                    if result.passed { wallet.claimTouchGrassBonus() }
                }
                if result.passed {
                    Haptics.notify(.success)
                    router.show(.success, "+15 minutes earned 🌿", result.reason)
                } else {
                    Haptics.notify(.warning)
                }
            } catch {
                Haptics.notify(.error)
                router.show(.failure, "Couldn't check your photo", error.localizedDescription)
            }
        }
    }
}
