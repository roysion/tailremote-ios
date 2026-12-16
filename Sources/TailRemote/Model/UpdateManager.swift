import Combine
import Foundation

@MainActor
final class UpdateManager: ObservableObject {
    enum Phase: Equatable {
        case idle
        case checking
        case upToDate
        case available(AppRelease)
        case downloading(Double)
        case verifying
        case ready(URL)
        case failed(String)

        var isBusy: Bool {
            switch self {
            case .checking, .downloading, .verifying:
                return true
            default:
                return false
            }
        }

        var indicatesUpdate: Bool {
            switch self {
            case .available, .downloading, .verifying, .ready:
                return true
            default:
                return false
            }
        }
    }

    enum DefaultsKey {
        static let autoCheck = "tr_auto_check_updates"
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var latestRelease: AppRelease?
    @Published var showsUpdateCard = false
    @Published private(set) var lastCheckedAt: Date?
    @Published var automaticallyChecksForUpdates: Bool {
        didSet {
            defaults.set(automaticallyChecksForUpdates, forKey: DefaultsKey.autoCheck)
        }
    }

    let currentVersionString: String
    let currentBuildString: String

    private let defaults: UserDefaults
    private let currentVersion: SemanticVersion?
    private var downloadTask: Task<Void, Never>?
    private var didCheckOnLaunch = false

    init() {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "0.0.0"
        let build = info?["CFBundleVersion"] as? String ?? "0"
        currentVersionString = version
        currentBuildString = build
        currentVersion = SemanticVersion(version)

        let defaults = UserDefaults.standard
        self.defaults = defaults
        if defaults.object(forKey: DefaultsKey.autoCheck) == nil {
            automaticallyChecksForUpdates = true
        } else {
            automaticallyChecksForUpdates = defaults.bool(forKey: DefaultsKey.autoCheck)
        }

        cleanupOldDownloads()
    }

    var hasAvailableUpdate: Bool {
        phase.indicatesUpdate
    }

    var isBusy: Bool {
        phase.isBusy
    }

    var canCheckForUpdates: Bool {
        if case .ready = phase { return false }
        return !phase.isBusy
    }

    func checkOnLaunchIfNeeded() async {
        guard automaticallyChecksForUpdates, !didCheckOnLaunch else { return }
        didCheckOnLaunch = true
        try? await Task.sleep(nanoseconds: 900_000_000)
        guard !Task.isCancelled, automaticallyChecksForUpdates else { return }
        await checkForUpdates(showCard: true)
    }

    func checkForUpdates(showCard: Bool = false) async {
        if case .ready = phase { return }
        guard !phase.isBusy else { return }
        showsUpdateCard = false
        phase = .checking

        do {
            let release = try await GitHubReleaseService.latestRelease()
            latestRelease = release
            lastCheckedAt = Date()

            guard let latest = release.version, let current = currentVersion else {
                phase = .failed("无法解析版本号。")
                return
            }

            if latest > current {
                guard release.isInstallable else {
                    phase = .failed(UpdateError.incompleteRelease.localizedDescription)
                    return
                }
                phase = .available(release)
                if showCard {
                    showsUpdateCard = true
                }
            } else {
                phase = .upToDate
                showsUpdateCard = false
            }
        } catch is CancellationError {
            phase = .idle
        } catch let error as URLError where error.code == .cancelled {
            phase = .idle
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    func closeUpdateCard() {
        showsUpdateCard = false
    }

    func startDownload() {
        guard let release = latestRelease else { return }
        guard let asset = release.ipaAsset else {
            phase = .failed(UpdateError.missingIPA.localizedDescription)
            showsUpdateCard = true
            return
        }
        guard !phase.isBusy else { return }

        downloadTask?.cancel()
        phase = .downloading(0)
        showsUpdateCard = true
        Haptics.impact(.light)

        downloadTask = Task { [weak self] in
            guard let self else { return }
            await self.performDownload(release: release, asset: asset)
        }
    }

    func cancelDownload() {
        downloadTask?.cancel()
    }

    func shareReadyFile() {
        guard case .ready(let fileURL) = phase else { return }
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            phase = .failed("下载的文件已被系统清理，请重新下载。")
            showsUpdateCard = true
            return
        }
        Haptics.impact(.light)
        _ = SystemShare.present(fileURL: fileURL)
    }

    func finishUpdate() {
        showsUpdateCard = false
    }

    private func performDownload(release: AppRelease, asset: ReleaseAsset) async {
        let destination = downloadDirectory()
            .appendingPathComponent(sanitizedFileComponent(asset.name))

        do {
            try await FileDownloader.download(
                from: asset.browserDownloadURL,
                to: destination
            ) { [weak self] fraction in
                Task { @MainActor in
                    guard let self, case .downloading = self.phase else { return }
                    self.phase = .downloading(fraction)
                }
            }

            try Task.checkCancellation()
            phase = .verifying

            guard let checksumAsset = release.checksumAsset else {
                throw UpdateError.incompleteRelease
            }

            var request = URLRequest(
                url: checksumAsset.browserDownloadURL,
                cachePolicy: .reloadIgnoringLocalCacheData,
                timeoutInterval: 15
            )
            request.setValue("TailRemote-iOS", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode) else {
                throw UpdateError.downloadFailed("校验文件下载失败。")
            }
            guard let text = String(data: data, encoding: .utf8),
                  let expected = FileDownloader.expectedSHA256(from: text) else {
                throw UpdateError.checksumMismatch
            }
            let actual = try FileDownloader.sha256Hex(of: destination)
            guard actual == expected else {
                try? FileManager.default.removeItem(at: destination)
                throw UpdateError.checksumMismatch
            }

            try Task.checkCancellation()
            phase = .ready(destination)
            downloadTask = nil
            Haptics.success()
            _ = SystemShare.present(fileURL: destination)
        } catch is CancellationError {
            handleDownloadFailure(destination: destination, release: release, error: nil)
        } catch let error as URLError where error.code == .cancelled {
            handleDownloadFailure(destination: destination, release: release, error: nil)
        } catch {
            handleDownloadFailure(destination: destination, release: release, error: error)
        }
    }

    private func handleDownloadFailure(
        destination: URL,
        release: AppRelease,
        error: Error?
    ) {
        try? FileManager.default.removeItem(at: destination)
        downloadTask = nil

        if let error {
            phase = .failed(error.localizedDescription)
            Haptics.warning()
            return
        }

        if let latest = release.version,
           let current = currentVersion,
           latest > current {
            phase = .available(release)
        } else {
            phase = .idle
        }
    }

    private func downloadDirectory() -> URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        let folder = base.appendingPathComponent("Updates", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func sanitizedFileComponent(_ value: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: ".-_"))
        let scalars = value.unicodeScalars.map { scalar -> String in
            allowed.contains(scalar) ? String(scalar) : "-"
        }
        return scalars.joined()
    }

    private func cleanupOldDownloads() {
        let folder = downloadDirectory()
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.contentModificationDateKey]
        ) else {
            return
        }

        let cutoff = Date().addingTimeInterval(-7 * 24 * 60 * 60)
        for file in files {
            let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?
                .contentModificationDate ?? .distantPast
            if modified < cutoff {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }
}
