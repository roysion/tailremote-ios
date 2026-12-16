import CryptoKit
import Foundation

/// A paired TailRemote host.
///
/// `token` is the TailRemote Direct Network access token shown by the host
/// (the `token=` value in the host's share URL / QR code). It is what this app
/// calls the "device code" during pairing.
struct Host: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var name: String
    var scheme: String
    var address: String
    var port: Int
    var token: String
    var createdAt: Date
    var lastUsed: Date

    /// URL of the host's built-in web viewer. When a token is present it is
    /// passed as a query item so the host can set its HttpOnly Direct cookie.
    var viewerURL: URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = address
        components.port = port
        if !token.isEmpty {
            components.queryItems = [URLQueryItem(name: "token", value: token)]
        }
        return components.url
    }

    /// Root URL of the host, without any credential.
    var baseURL: URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = address
        components.port = port
        return components.url
    }

    var displayAddress: String {
        let hostPart = address.contains(":") ? "[\(address)]" : address
        let defaultPort = scheme == "https" ? 7443 : 7444
        if port == defaultPort {
            return "\(scheme)://\(hostPart)"
        }
        return "\(scheme)://\(hostPart):\(port)"
    }

    /// Human-friendly "last used" label for device cards.
    var lastUsedDescription: String {
        let interval = max(0, Date().timeIntervalSince(lastUsed))
        if interval < 60 { return "刚刚用过" }
        if interval < 3600 { return "\(Int(interval / 60)) 分钟前用过" }
        if interval < 86_400 { return "\(Int(interval / 3600)) 小时前用过" }
        let days = Int(interval / 86_400)
        if days == 1 { return "昨天用过" }
        return "\(days) 天前用过"
    }

    /// Parse a TailRemote share link, e.g.
    /// `http://192.168.1.20:7444/?token=0123456789abcdef0123456789abcdef`.
    /// Tailscale links (`https://machine.tailnet.ts.net:7443/`) have no token.
    static func parseShareURL(_ raw: String) -> Host? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let components = URLComponents(string: trimmed),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let hostname = components.host,
              !hostname.isEmpty else {
            return nil
        }

        let port = components.port ?? (scheme == "https" ? 7443 : 7444)
        guard (1...65535).contains(port) else { return nil }

        let token = components.queryItems?.first(where: { $0.name == "token" })?.value ?? ""
        let now = Date()
        return Host(
            id: UUID(),
            name: hostname,
            scheme: scheme,
            address: hostname,
            port: port,
            token: token,
            createdAt: now,
            lastUsed: now
        )
    }
}

extension Host {
    /// A short, non-reversible label for the saved access token. It is only for
    /// display; connecting always uses the full token.
    var tokenFingerprint: String {
        guard !token.isEmpty else { return "无令牌（Tailscale）" }
        let digest = SHA256.hash(data: Data(token.utf8))
        return digest.prefix(4).map { String(format: "%02x", Int($0)) }.joined().uppercased()
    }
}
