import Foundation

struct SemanticVersion: Comparable, Equatable, Sendable {
    let components: [Int]

    init?(_ raw: String) {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("v") || value.hasPrefix("V") {
            value.removeFirst()
        }
        if let plus = value.firstIndex(of: "+") {
            value = String(value[..<plus])
        }
        if let dash = value.firstIndex(of: "-") {
            value = String(value[..<dash])
        }

        let pieces = value.split(separator: ".")
        guard !pieces.isEmpty else { return nil }

        var numbers: [Int] = []
        for piece in pieces {
            guard let number = Int(piece) else { return nil }
            numbers.append(number)
        }
        components = numbers
    }

    static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        let count = max(lhs.components.count, rhs.components.count)
        for index in 0..<count {
            let left = index < lhs.components.count ? lhs.components[index] : 0
            let right = index < rhs.components.count ? rhs.components[index] : 0
            if left != right { return left < right }
        }
        return false
    }
}

struct ReleaseAsset: Equatable, Sendable {
    let name: String
    let browserDownloadURL: URL
    let size: Int
}

struct AppRelease: Equatable, Identifiable, Sendable {
    let tagName: String
    let title: String
    let notes: String
    let htmlURL: URL
    let assets: [ReleaseAsset]

    var id: String { tagName }

    var version: SemanticVersion? {
        SemanticVersion(tagName)
    }

    var displayVersion: String {
        tagName.hasPrefix("v") || tagName.hasPrefix("V")
            ? String(tagName.dropFirst())
            : tagName
    }

    var ipaAsset: ReleaseAsset? {
        assets.first { $0.name.lowercased().hasSuffix(".ipa") }
    }

    /// Only accept a checksum that explicitly belongs to the IPA asset.
    var checksumAsset: ReleaseAsset? {
        guard let ipa = ipaAsset else { return nil }
        let base = ipa.name.lowercased()
        return assets.first { asset in
            let name = asset.name.lowercased()
            return name == base + ".sha256" || name == base + ".sha256sum"
        }
    }

    var isInstallable: Bool {
        ipaAsset != nil && checksumAsset != nil
    }
}

enum UpdateError: LocalizedError {
    case invalidURL
    case invalidResponse
    case noRelease
    case rateLimited
    case server(Int)
    case missingIPA
    case incompleteRelease
    case downloadFailed(String)
    case checksumMismatch

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "更新地址无效。"
        case .invalidResponse:
            return "GitHub 返回了无法识别的响应。"
        case .noRelease:
            return "当前没有可用的正式版本。"
        case .rateLimited:
            return "GitHub API 请求过于频繁，请稍后再试。"
        case .server(let code):
            return "检查更新失败（HTTP \(code)）。"
        case .missingIPA:
            return "这个版本没有附带可下载的 IPA 文件。"
        case .incompleteRelease:
            return "这个版本缺少 IPA 或对应的 SHA-256 校验文件，已拒绝更新。"
        case .downloadFailed(let reason):
            return "下载更新失败：\(reason)"
        case .checksumMismatch:
            return "文件 SHA-256 校验失败，已删除下载的文件。"
        }
    }
}

enum GitHubReleaseService {
    static let latestReleaseURL = URL(
        string: "https://api.github.com/repos/roysion/tailremote-ios/releases/latest"
    )!

    static func latestRelease() async throws -> AppRelease {
        var request = URLRequest(
            url: latestReleaseURL,
            cachePolicy: .reloadIgnoringLocalCacheData,
            timeoutInterval: 20
        )
        request.httpMethod = "GET"
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("TailRemote-iOS", forHTTPHeaderField: "User-Agent")
        request.setValue("no-store", forHTTPHeaderField: "Cache-Control")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw UpdateError.invalidResponse
        }

        switch http.statusCode {
        case 200..<300:
            break
        case 404:
            throw UpdateError.noRelease
        case 403, 429:
            throw UpdateError.rateLimited
        default:
            throw UpdateError.server(http.statusCode)
        }

        let dto = try JSONDecoder().decode(ReleaseDTO.self, from: data)
        guard !dto.draft, !dto.prerelease else {
            throw UpdateError.noRelease
        }
        guard let htmlURL = URL(string: dto.htmlURL) else {
            throw UpdateError.invalidResponse
        }

        let assets = dto.assets.compactMap { asset -> ReleaseAsset? in
            guard let url = URL(string: asset.browserDownloadURL) else { return nil }
            return ReleaseAsset(name: asset.name, browserDownloadURL: url, size: asset.size)
        }

        let trimmedTitle = dto.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return AppRelease(
            tagName: dto.tagName,
            title: trimmedTitle.isEmpty ? dto.tagName : trimmedTitle,
            notes: dto.body ?? "",
            htmlURL: htmlURL,
            assets: assets
        )
    }
}

private struct ReleaseDTO: Decodable {
    let tagName: String
    let name: String?
    let body: String?
    let htmlURL: String
    let draft: Bool
    let prerelease: Bool
    let assets: [AssetDTO]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name
        case body
        case htmlURL = "html_url"
        case draft
        case prerelease
        case assets
    }

    struct AssetDTO: Decodable {
        let name: String
        let browserDownloadURL: String
        let size: Int

        enum CodingKeys: String, CodingKey {
            case name
            case size
            case browserDownloadURL = "browser_download_url"
        }
    }
}
