import ImageIO
import UIKit

struct TouchGrassVerdict: Decodable, Equatable {
    let passed: Bool
    let reason: String
}

enum TouchGrassError: LocalizedError {
    case notConfigured
    case server(String)
    case unreadableResponse

    var errorDescription: String? {
        switch self {
        case .notConfigured: return "The photo check isn't set up yet."
        case let .server(message): return message
        case .unreadableResponse: return "Something went wrong. Please try again."
        }
    }
}

/// A photo shrunk once for both the screen and the upload.
struct PreparedPhoto: @unchecked Sendable {
    static let maxDimension: CGFloat = 1280

    let preview: UIImage
    let jpeg: Data

    init?(_ image: UIImage) {
        let small = image.resizedForUpload(maxDimension: Self.maxDimension)
        guard let jpeg = small.jpegData(compressionQuality: 0.7) else { return nil }
        preview = small
        self.jpeg = jpeg
    }
}

/// Sends a "Touch Grass" photo to the StepLock server, which checks it.
/// The Anthropic API key lives on the server (server/worker.js), never in the app.
enum TouchGrassService {
    static func verify(jpeg: Data, challenge: Challenge) async throws -> TouchGrassVerdict {
        guard let url = ServerConfig.verifyURL else { throw TouchGrassError.notConfigured }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(ServerConfig.appToken, forHTTPHeaderField: "x-steplock-app")
        request.httpBody = try JSONEncoder().encode(["image": jpeg.base64EncodedString(), "challenge": challenge.id])

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw TouchGrassError.server("Couldn't connect. Check your internet and try again.")
        }

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let message = (try? JSONDecoder().decode(ServerError.self, from: data))?.error
            throw TouchGrassError.server(message ?? "The photo check is busy. Try again in a moment.")
        }
        guard let verdict = try? JSONDecoder().decode(TouchGrassVerdict.self, from: data) else {
            throw TouchGrassError.unreadableResponse
        }
        return verdict
    }

    private struct ServerError: Decodable { let error: String }
}

extension UIImage {
    /// Downscales so the longest edge is at most `maxDimension` points, at 1x scale.
    func resizedForUpload(maxDimension: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        let ratio = longest > maxDimension ? maxDimension / longest : 1
        let target = CGSize(width: (size.width * ratio).rounded(), height: (size.height * ratio).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }

    /// Decodes image data straight to a small size, upright. Much lighter than decoding
    /// a 48-megapixel photo in full.
    static func downsampled(from data: Data, maxPixelSize: CGFloat = PreparedPhoto.maxDimension) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return nil
        }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return UIImage(cgImage: image)
    }
}
