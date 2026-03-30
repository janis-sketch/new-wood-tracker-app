import UIKit

// Replace with your deployed Cloudflare Worker URL after running `wrangler deploy`
private let workerURLString = "https://woodtrack-vision.YOUR_ACCOUNT.workers.dev"

struct VisionResult {
    let count: Int
    let confidence: String
    let notes: String
}

enum VisionError: LocalizedError {
    case offline
    case serverError(String)
    case invalidResponse
    case imageTooLarge

    var errorDescription: String? {
        switch self {
        case .offline: return "No internet connection"
        case .serverError(let msg): return "Vision service error: \(msg)"
        case .invalidResponse: return "Unexpected response from server"
        case .imageTooLarge: return "Image could not be compressed small enough"
        }
    }
}

actor VisionService {
    static let shared = VisionService()

    private struct WorkerRequest: Encodable {
        let image_base64: String
        let mime_type: String
    }

    private struct WorkerSuccess: Decodable {
        let count: Int
        let confidence: String
        let notes: String?
    }

    private struct WorkerError: Decodable {
        let error: String
        let message: String
    }

    func analyzeImage(_ image: UIImage) async throws -> VisionResult {
        guard let imageData = compressToMaxSize(image) else {
            throw VisionError.imageTooLarge
        }

        let base64 = imageData.base64EncodedString()
        let body = WorkerRequest(image_base64: base64, mime_type: "image/jpeg")

        guard let url = URL(string: workerURLString) else {
            throw VisionError.serverError("Invalid worker URL — update workerURLString in VisionService.swift")
        }

        var request = URLRequest(url: url, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)

        return try await withRetry(maxAttempts: 3, baseDelay: 2) {
            try await self.performRequest(request)
        }
    }

    private func performRequest(_ request: URLRequest) async throws -> VisionResult {
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch let urlError as URLError {
            if urlError.code == .notConnectedToInternet ||
               urlError.code == .networkConnectionLost {
                throw VisionError.offline
            }
            throw urlError
        }

        guard let http = response as? HTTPURLResponse else {
            throw VisionError.invalidResponse
        }

        if http.statusCode == 200 {
            if let success = try? JSONDecoder().decode(WorkerSuccess.self, from: data) {
                return VisionResult(
                    count: max(0, success.count),
                    confidence: success.confidence,
                    notes: success.notes ?? ""
                )
            }
        }

        if let errBody = try? JSONDecoder().decode(WorkerError.self, from: data) {
            throw VisionError.serverError(errBody.message)
        }
        throw VisionError.invalidResponse
    }

    // Compress JPEG iteratively until ≤ 1.2 MB
    private func compressToMaxSize(_ image: UIImage, maxBytes: Int = 1_200_000) -> Data? {
        var quality: CGFloat = 0.85
        while quality > 0.05 {
            if let data = image.jpegData(compressionQuality: quality), data.count <= maxBytes {
                return data
            }
            quality -= 0.1
        }
        // Last attempt at minimum quality
        return image.jpegData(compressionQuality: 0.05)
    }
}

// Generic retry helper with exponential back-off
private func withRetry<T>(
    maxAttempts: Int,
    baseDelay: Double,
    operation: () async throws -> T
) async throws -> T {
    var lastError: Error?
    for attempt in 0..<maxAttempts {
        do {
            return try await operation()
        } catch VisionError.offline {
            throw VisionError.offline  // Don't retry offline errors
        } catch {
            lastError = error
            if attempt < maxAttempts - 1 {
                let delay = baseDelay * pow(2.0, Double(attempt))
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            }
        }
    }
    throw lastError ?? VisionError.invalidResponse
}
