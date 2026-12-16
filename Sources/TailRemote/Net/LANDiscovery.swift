import Darwin
import Foundation

struct DiscoveredHost: Sendable, Hashable {
    let name: String
    let address: String
    let port: Int
}

/// Finds a TailRemote Direct-mode host on the current Wi-Fi LAN by trying the
/// supplied access token against `/api/device` on every address in the /24.
///
/// The official host does not advertise via Bonjour, and its Direct listener
/// only accepts requests carrying a session cookie, so a token is both the
/// credential and the thing that makes the host identifiable. This is the
/// "enter the device code and the app finds the host" pairing flow.
///
/// macOS and Windows name the cookie `tr_direct`; Omarchy/Arch Linux names it
/// `tr_auth` (see upstream `Server.swift`, `HostAuth.cpp`, `tr_host_http.c`).
/// The probe sends both so one code path works for every host platform.
enum LANDiscovery {
    static let defaultPort = 7444

    @MainActor
    static func findHost(
        token: String,
        port: Int,
        progress: @escaping (_ scanned: Int, _ total: Int) -> Void
    ) async -> DiscoveredHost? {
        let network = localNetwork()
        guard !network.prefixes.isEmpty else {
            progress(0, 0)
            return nil
        }

        var candidates: [String] = []
        var seen = Set<String>()
        for prefix in network.prefixes {
            for last in 1...254 {
                let ip = "\(prefix).\(last)"
                if network.addresses.contains(ip) || seen.contains(ip) { continue }
                seen.insert(ip)
                candidates.append(ip)
            }
        }

        let total = candidates.count
        progress(0, total)

        let session = makeSession()
        defer { session.invalidateAndCancel() }

        var scanned = 0
        var found: DiscoveredHost?
        let batchSize = 40
        var index = 0

        while index < candidates.count && found == nil {
            if Task.isCancelled { break }
            let end = min(index + batchSize, candidates.count)
            let batch = Array(candidates[index..<end])
            index = end

            let hit = await withTaskGroup(
                of: DiscoveredHost?.self,
                returning: DiscoveredHost?.self
            ) { group in
                for ip in batch {
                    group.addTask {
                        await probe(address: ip, port: port, token: token, session: session)
                    }
                }

                var batchHit: DiscoveredHost?
                for await candidate in group {
                    scanned += 1
                    if let candidate, batchHit == nil {
                        batchHit = candidate
                        group.cancelAll()
                    }
                }
                return batchHit
            }

            progress(scanned, total)
            if let hit { found = hit }
        }

        return found
    }

    // MARK: - Probing

    private static func probe(
        address: String,
        port: Int,
        token: String,
        session: URLSession
    ) async -> DiscoveredHost? {
        guard !token.isEmpty,
              !token.contains("\r"),
              !token.contains("\n"),
              let url = URL(string: "http://\(address):\(port)/api/device") else {
            return nil
        }

        var request = URLRequest(
            url: url,
            cachePolicy: .reloadIgnoringLocalAndRemoteCacheData,
            timeoutInterval: 1.5
        )
        request.httpMethod = "GET"
        request.setValue("tr_direct=\(token); tr_auth=\(token)", forHTTPHeaderField: "Cookie")
        request.setValue("no-store", forHTTPHeaderField: "Cache-Control")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return nil
            }
            guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  (object["service"] as? String) == "tailremote" else {
                return nil
            }
            let rawName = (object["name"] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return DiscoveredHost(
                name: rawName.isEmpty ? address : rawName,
                address: address,
                port: port
            )
        } catch {
            return nil
        }
    }

    private static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 1.5
        configuration.timeoutIntervalForResource = 3
        configuration.waitsForConnectivity = false
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        configuration.httpCookieAcceptPolicy = .never
        configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }

    // MARK: - Local network detection

    /// Returns /24 prefixes and this device's IPv4 addresses for `en*` and
    /// `bridge*` interfaces (Wi-Fi / Ethernet). Cellular and tunnel interfaces
    /// are deliberately excluded.
    private static func localNetwork() -> (prefixes: [String], addresses: Set<String>) {
        var interfacePointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&interfacePointer) == 0, let first = interfacePointer else {
            return ([], [])
        }
        defer { freeifaddrs(first) }

        var prefixes: [String] = []
        var addresses = Set<String>()
        var cursor: UnsafeMutablePointer<ifaddrs>? = first

        while let interface = cursor {
            defer { cursor = interface.pointee.ifa_next }

            let flags = Int32(interface.pointee.ifa_flags)
            guard (flags & IFF_UP) != 0, (flags & IFF_LOOPBACK) == 0 else { continue }

            let name = String(cString: interface.pointee.ifa_name)
            guard name.hasPrefix("en") || name.hasPrefix("bridge") else { continue }

            guard let address = interface.pointee.ifa_addr,
                  address.pointee.sa_family == UInt8(AF_INET) else {
                continue
            }

            var hostBuffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let result = getnameinfo(
                address,
                socklen_t(address.pointee.sa_len),
                &hostBuffer,
                socklen_t(hostBuffer.count),
                nil,
                0,
                NI_NUMERICHOST
            )
            guard result == 0 else { continue }

            let ip = String(cString: hostBuffer)
            guard !ip.hasPrefix("127."), !ip.hasPrefix("169.254.") else { continue }

            let parts = ip.split(separator: ".")
            guard parts.count == 4 else { continue }
            let prefix = parts.prefix(3).joined(separator: ".")

            addresses.insert(ip)
            if !prefixes.contains(prefix) {
                prefixes.append(prefix)
            }
        }

        return (prefixes, addresses)
    }
}
