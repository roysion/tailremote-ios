import Combine
import Foundation

@MainActor
final class HostStore: ObservableObject {
    @Published private(set) var hosts: [Host] = []
    @Published private(set) var lastPersistenceError: String?

    private let keychain = KeychainStore(service: "com.roysion.tailremote", account: "hosts.v1")

    init() {
        reload()
    }

    func reload() {
        guard let data = keychain.read() else {
            hosts = []
            return
        }
        guard let decoded = try? JSONDecoder().decode([Host].self, from: data) else {
            lastPersistenceError = "本机保存的主机记录无法读取。"
            hosts = []
            return
        }
        hosts = decoded.sorted { $0.lastUsed > $1.lastUsed }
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

    func remove(_ host: Host) {
        hosts.removeAll { $0.id == host.id }
        persist()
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
