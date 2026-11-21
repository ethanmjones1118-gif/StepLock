import Foundation

/// Where the app sends Touch Grass photos. The server holds the Anthropic API key,
/// so nobody using the app needs one. See server/README.md.
enum ServerConfig {
    /// Your Cloudflare Worker address, e.g. "https://steplock.yourname.workers.dev".
    /// Leave empty until the server is deployed.
    static let baseURL = "https://steplock.ethanmjones1118.workers.dev"

    /// Must match APP_TOKEN in server/worker.js.
    static let appToken = "cb8b3212ca3e85d631766a53d2ce0d55"

    static var verifyURL: URL? {
        let trimmed = baseURL.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        return URL(string: trimmed)?.appendingPathComponent("verify")
    }

    static var isConfigured: Bool { verifyURL != nil }
}
