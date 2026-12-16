import CryptoKit
import Foundation

enum FileDownloader {
    /// Streams a download to `destination` and reports fractions from 0...1.
    /// The destination is removed again if the task is cancelled or fails.
    static func download(
        from url: URL,
        to destination: URL,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        var request = URLRequest(
            url: url,
            cachePolicy: .reloadIgnoringLocalCacheData,
            timeoutInterval: 30
        )
        request.setValue("TailRemote-iOS", forHTTPHeaderField: "User-Agent")

        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw UpdateError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            throw UpdateError.downloadFailed("HTTP \(http.statusCode)")
        }

        let expected = response.expectedContentLength
        let folder = destination.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        guard FileManager.default.createFile(atPath: destination.path, contents: nil) else {
            throw UpdateError.downloadFailed("无法创建更新文件。")
        }

        var completed = false
        defer {
            if !completed {
                try? FileManager.default.removeItem(at: destination)
            }
        }

        let handle = try FileHandle(forWritingTo: destination)
        defer { try? handle.close() }

        var buffer = Data()
        buffer.reserveCapacity(64 * 1024)
        var received: Int64 = 0

        for try await byte in bytes {
            try Task.checkCancellation()
            buffer.append(byte)
            received += 1

            if buffer.count >= 64 * 1024 {
                try handle.write(contentsOf: buffer)
                buffer.removeAll(keepingCapacity: true)
                if expected > 0 {
                    progress(min(1, Double(received) / Double(expected)))
                }
            }
        }

        if !buffer.isEmpty {
            try handle.write(contentsOf: buffer)
        }
        if expected > 0 {
            progress(1)
        }
        completed = true
    }

    static func sha256Hex(of fileURL: URL) throws -> String {
        let data = try Data(contentsOf: fileURL, options: .mappedIfSafe)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", Int($0)) }.joined()
    }

    /// Accepts both `hash  filename` and a bare 64-character hash.
    static func expectedSHA256(from checksumText: String) -> String? {
        guard let firstToken = checksumText
            .split(whereSeparator: { $0.isWhitespace })
            .first else {
            return nil
        }
        let normalized = String(firstToken)
            .lowercased()
            .trimmingCharacters(in: CharacterSet(charactersIn: "*"))
        guard normalized.count == 64,
              normalized.allSatisfy({ $0.isHexDigit }) else {
            return nil
        }
        return normalized
    }
}
