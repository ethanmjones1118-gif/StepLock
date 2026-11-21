import Foundation

/// The daily "find something outside" target. Everyone gets the same one on the same day.
/// Ids and titles must match CHALLENGES in server/worker.js.
struct Challenge: Equatable {
    let id: String
    let title: String
    let emoji: String

    static let all: [Challenge] = [
        Challenge(id: "tree", title: "a tree", emoji: "🌳"),
        Challenge(id: "red", title: "something red", emoji: "🔴"),
        Challenge(id: "sign", title: "a sign", emoji: "🪧"),
        Challenge(id: "flower", title: "a flower", emoji: "🌼"),
        Challenge(id: "mailbox", title: "a mailbox", emoji: "📫"),
        Challenge(id: "yellow", title: "something yellow", emoji: "🟡"),
        Challenge(id: "grass", title: "grass", emoji: "🌱"),
        Challenge(id: "bike", title: "a bike", emoji: "🚲"),
        Challenge(id: "rock", title: "a rock", emoji: "🪨"),
        Challenge(id: "blue", title: "something blue", emoji: "🔵"),
        Challenge(id: "leaf", title: "a leaf", emoji: "🍃"),
    ]

    /// Today's challenge. The first swap jumps half the list ahead, so it isn't tomorrow's
    /// challenge; further swaps (testing mode only) step through the rest.
    static func forDay(_ date: Date, swaps: Int, calendar: Calendar = .current) -> Challenge {
        let reference = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)) ?? .distantPast
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: reference), to: calendar.startOfDay(for: date)).day ?? 0
        let offset = swaps > 0 ? all.count / 2 + (swaps - 1) : 0
        let index = (days + offset) % all.count
        return all[(index + all.count) % all.count]
    }
}
