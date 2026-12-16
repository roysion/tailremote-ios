import Combine
import Foundation

enum HostConnectionStatus: Equatable, Sendable {
    case unknown
    case checking
    case online
    case offline
}

@MainActor
final class HostStore: ObservableObject {
    @Published private(set) var hosts: [Host] = []
    @Published private(set) var statuses: [UUID: HostConnectionStatus] = [:]
    @Published private(set) var lastPersistenceError: String?

    private let keychain = KeychainStore(service: "com.roysion.tailremote", account: "hosts.v1")
    private var lastStatusRefresh: Date?
    private var isRefreshingStatuses = false
    private var needsStatusRefresh = false

    init() {
        reload()
    }

    func reload() {
        guard let data = keychain.read() else {
            hosts = []
            statuses = [:]
            return
        }
        guard let decoded = try? JSONDecoder().decode([Host].self, from: data) else {
            lastPersistenceError = "本机保存的主机记录无法读取。"
            hosts = []
            statuses = [:]
            return
        }
        hosts = decoded.sorted { $0.lastUsed > $1.lastUsed }
        statuses = Dictionary(
            uniqueKeysWithValues: hosts.map { ($0.id, HostConnectionStatus.unknown) }
        )
    }

    @discardableResult
    func upsert(_ input: Host) -> Host {
        var host = input
        host.name = host.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if host.name.isEmpty { host.name = host.address }

        if let index = hosts.firstIndex(where: {
            $0.id == host.id ||
                ($0.scheme == host.scheme && $0.address == host.address && $0.port == host.port)
        }) {
            host.id = hosts[index].id
            host.createdAt = hosts[index].createdAt
            hosts[index] = host
        } else {
            hosts.append(host)
        }

        statuses[host.id] = .unknown
        persist()
        return host
    }

    func touch(_ host: Host) {
        guard let index = hosts.firstIndex(where: { $0.id == host.id }) else { return }
        hosts[index].lastUsed = Date()
        persist()
    }

    func rename(_ host: Host, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = hosts.firstIndex(where: { $0.id == host.id }) else { return }
        hosts[index].name = trimmed
        persist()
    }

    func updateToken(_ host: Host, token: String) {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = hosts.firstIndex(where: { $0.id == host.id }) else { return }
        hosts[index].token = trimmed
        statuses[host.id] = .unknown
        persist()
    }

    func remove(_ host: Host) {
        hosts.removeAll { $0.id == host.id }
        statuses.removeValue(forKey: host.id)
        persist()
    }

    /// Probes every saved host concurrently and publishes an online/offline
    /// badge. Uses the same `/api/device` contract as pairing so macOS,
    /// Windows, and Linux hosts all work.
    func refreshStatuses() async {
        if isRefreshingStatuses {
            needsStatusRefresh = true
            return
        }
        isRefreshingStatuses = true
        defer {
            isRefreshingStatuses = false
            if needsStatusRefresh {
                needsStatusRefresh = false
                Task { await self.refreshStatuses() }
            }
        }

        let snapshot = hosts
        guard !snapshot.isEmpty else {
            statuses = [:]
            lastStatusRefresh = Date()
            return
        }

        let fingerprints = Dictionary(
            uniqueKeysWithValues: snapshot.map { ($0.id, Self.fingerprint(for: $0)) }
        )
        for host in snapshot {
            statuses[host.id] = .checking
        }

        let results = await withTaskGroup(
            of: (UUID, String, HostConnectionStatus).self,
            returning: [(UUID, String, HostConnectionStatus)].self
        ) { group in
            for host in snapshot {
                let fingerprint = fingerprints[host.id] ?? ""
                group.addTask {
                    let info = await PairingService.fetchDeviceInfo(host: host, timeout: 2.5)
                    let status: HostConnectionStatus =
                        info?.service == "tailremote" ? .online : .offline
                    return (host.id, fingerprint, status)
                }
            }

            var collected: [(UUID, String, HostConnectionStatus)] = []
            for await result in group {
                collected.append(result)
            }
            return collected
        }

        if Task.isCancelled {
            for host in snapshot where statuses[host.id] == .checking {
                statuses[host.id] = .unknown
            }
            return
        }

        var next = statuses
        for (id, fingerprint, status) in results {
            guard let current = hosts.first(where: { $0.id == id }),
                  Self.fingerprint(for: current) == fingerprint else {
                continue
            }
            next[id] = status
        }
        let validIDs = Set(hosts.map { $0.id })
        next = next.filter { validIDs.contains($0.key) }
        statuses = next
        lastStatusRefresh = Date()
    }

    func refreshStatusesIfNeeded(minInterval: TimeInterval = 30) async {
        if let lastStatusRefresh,
           Date().timeIntervalSince(lastStatusRefresh) < minInterval {
            return
        }
        await refreshStatuses()
    }

    private static func fingerprint(for host: Host) -> String {
        "\(host.scheme)|\(host.address)|\(host.port)|\(host.token)"
    }

    private func persist() {
        let sorted = hosts.sorted { $0.lastUsed > $1.lastUsed }
        guard let data = try? JSONEncoder().encode(sorted) else {
            lastPersistenceError = "无法序列化主机记录。"
            return
        }
        if keychain.write(data) {
            lastPersistenceError = nil
        } else {
            lastPersistenceError = "无法写入本机钥匙串。"
        }
        hosts = sorted
    }
}
