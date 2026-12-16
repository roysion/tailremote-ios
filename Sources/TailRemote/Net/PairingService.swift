import Foundation

struct DeviceInfo: Decodable, Sendable {
    let service: String?
    let name: String?
}

/// Reads the host's `/api/device` endpoint. On a Direct (LAN) host this needs
/// the same session cookie the web viewer receives after opening the share
/// URL (`tr_direct` on macOS/Windows, `tr_auth` on Omarchy/Arch Linux; both
/// are sent here). Tailscale hosts answer without a token once the device is
/// on the tailnet. Failure is non-fatal: the host can still be saved and the viewer
/// will show its own connection error if it is unreachable.
enum PairingService {
    static func fetchDeviceInfo(host: Host, timeout: TimeInterval = 3.0) async -> DeviceInfo? {
        guard let baseURL = host.baseURL,
              !host.token.contains("\r"),
              !host.token.contains("\n") else {
            return nil
        }

        let url = baseURL.appendingPathComponent("api/device")
        var request = URLRequest(
            url: url,
            cachePolicy: .reloadIgnoringLocalAndRemoteCacheData,
            timeoutInterval: timeout
        )
        request.httpMethod = "GET"
        request.setValue("no-store", forHTTPHeaderField: "Cache-Control")
        if !host.token.isEmpty {
            request.setValue("tr_direct=\(host.token); tr_auth=\(host.token)", forHTTPHeaderField: "Cookie")
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout + 1
        configuration.waitsForConnectivity = false
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCache = nil
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return nil
            }
            return try? JSONDecoder().decode(DeviceInfo.self, from: data)
        } catch {
            return nil
        }
    }
}
