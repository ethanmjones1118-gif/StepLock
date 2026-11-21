import Foundation

/// One switch for testing. While on:
/// - the Outside photo check can be submitted any number of times a day (each pass adds +15),
/// - Swap can be used repeatedly to cycle through every challenge,
/// - the Outside tab says "Testing mode" so it's obvious.
///
/// ⚠️ Set to `false` before judging, then rebuild.
enum TestingMode {
    static let enabled = true
}
