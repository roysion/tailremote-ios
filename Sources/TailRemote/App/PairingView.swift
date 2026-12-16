import SwiftUI
import UIKit

enum PairingMode: String, CaseIterable, Identifiable {
    case scan
    case code
    case manual

    var id: String { rawValue }

    var title: String {
        switch self {
        case .scan:
            return "扫码"
        case .code:
            return "设备码"
        case .manual:
            return "手动"
        }
    }

    var icon: String {
        switch self {
        case .scan:
            return "qrcode.viewfinder"
        case .code:
            return "key.fill"
        case .manual:
            return "square.and.pencil"
        }
    }
}

struct PairingView: View {
    let onPaired: (Host) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var mode: PairingMode
    @State private var code = ""
    @State private var codePort = "7444"
    @State private var linkText = ""
    @State private var manualAddress = ""
    @State private var manualPort = "7444"
    @State private var manualToken = ""

    @State private var isSearching = false
    @State private var searchTask: Task<Void, Never>?
    @State private var scannedCount = 0
    @State private var candidateCount = 0
    @State private var isPairing = false
    @State private var errorText: String?
    @State private var showScanner = false

    init(initialMode: PairingMode = .code, onPaired: @escaping (Host) -> Void) {
        self.onPaired = onPaired
        _mode = State(initialValue: initialMode)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        modePicker

                        switch mode {
                        case .scan:
                            scanCard
                        case .code:
                            codeCard
                        case .manual:
                            manualCard
                        }

                        if let errorText {
                            NoticeBanner(
                                icon: "exclamationmark.triangle.fill",
                                message: errorText
                            )
                        }

                        helpCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 40)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("添加主机")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                    .disabled(isPairing)
                }
            }
            .sheet(isPresented: $showScanner) {
                QRScannerSheet { value in
                    handleScanned(value)
                }
            }
            .overlay {
                if isPairing {
                    BlockingLoadingOverlay(title: "正在配对…")
                }
            }
            .interactiveDismissDisabled(isPairing)
            .onChange(of: mode) { newMode in
                errorText = nil
                if newMode != .code {
                    searchTask?.cancel()
                    searchTask = nil
                    isSearching = false
                }
            }
            .onDisappear {
                searchTask?.cancel()
            }
        }
    }

    // MARK: - Mode picker

    private var modePicker: some View {
        HStack(spacing: 4) {
            ForEach(PairingMode.allCases) { item in
                Button {
                    Haptics.impact()
                    withAnimation(.easeOut(duration: 0.2)) {
                        mode = item
                    }
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: item.icon)
                            .font(.system(size: 15, weight: .semibold))
                        Text(item.title)
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(mode == item ? Color.black : Color.white.opacity(0.65))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        mode == item ? AppTheme.accent : Color.clear,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            Color.white.opacity(0.05),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppTheme.hairline, lineWidth: 1)
        )
    }

    // MARK: - Scan

    private var scanCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                IconTile(systemName: "qrcode.viewfinder", tint: AppTheme.accent, size: 56)
                VStack(alignment: .leading, spacing: 4) {
                    Text("扫描主机二维码")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("主机面板上的二维码已包含 IP、端口和访问令牌。")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            Button {
                Haptics.impact()
                showScanner = true
            } label: {
                Label("打开相机", systemImage: "camera.viewfinder")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(isPairing || isSearching)

            Divider().overlay(AppTheme.hairline)

            LabeledField(
                title: "或粘贴分享链接",
                icon: "link",
                placeholder: "http://192.168.1.20:7444/?token=...",
                text: $linkText,
                keyboardType: .URL
            )

            HStack(spacing: 10) {
                Button {
                    if let string = UIPasteboard.general.string {
                        linkText = string
                        Haptics.impact()
                    }
                } label: {
                    Label("粘贴", systemImage: "doc.on.clipboard")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(SecondaryButtonStyle())

                Button {
                    pairFromLink()
                } label: {
                    Label("解析并配对", systemImage: "link")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(
                    linkText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                        isPairing ||
                        isSearching
                )
            }
        }
        .padding(18)
        .glassCard()
    }

    // MARK: - Device code

    private var codeCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                IconTile(systemName: "key.fill", tint: AppTheme.accentBlue, size: 56)
                VStack(alignment: .leading, spacing: 4) {
                    Text("用设备码查找主机")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("输入访问令牌后扫描当前 Wi-Fi 的 /24 网段，自动找到接受该令牌的主机。")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            LabeledField(
                title: "设备码 / 访问令牌",
                icon: "number",
                placeholder: "32 位访问令牌",
                text: $code,
                keyboardType: .asciiCapable
            )
            LabeledField(
                title: "Direct 端口",
                icon: "network",
                placeholder: "7444",
                text: $codePort,
                keyboardType: .numberPad
            )

            Button {
                startCodeSearch()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                    Text(isSearching ? "正在查找局域网主机…" : "在局域网查找并配对")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(isSearching || isPairing)

            if isSearching {
                VStack(alignment: .leading, spacing: 8) {
                    if candidateCount > 0 {
                        ProgressView(
                            value: Double(scannedCount),
                            total: Double(max(candidateCount, 1))
                        )
                        .tint(AppTheme.accent)
                        Text("已扫描 \(scannedCount) / \(candidateCount) 个地址")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    } else {
                        HStack(spacing: 8) {
                            ProgressView()
                                .tint(.white)
                            Text("正在获取本机局域网地址…")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }

                    Button("停止搜索") {
                        searchTask?.cancel()
                        searchTask = nil
                        isSearching = false
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                }
                .padding(14)
                .background(
                    Color.black.opacity(0.18),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
            }
        }
        .padding(18)
        .glassCard()
    }

    // MARK: - Manual

    private var manualCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                IconTile(
                    systemName: "square.and.pencil",
                    tint: AppTheme.accentPurple,
                    size: 56
                )
                VStack(alignment: .leading, spacing: 4) {
                    Text("手动填写")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("已知主机 IP 或自定义端口时使用。")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer(minLength: 0)
            }

            LabeledField(
                title: "主机 IP 或域名",
                icon: "network",
                placeholder: "192.168.1.20",
                text: $manualAddress,
                keyboardType: .numbersAndPunctuation
            )
            LabeledField(
                title: "端口",
                icon: "number",
                placeholder: "7444",
                text: $manualPort,
                keyboardType: .numberPad
            )
            LabeledField(
                title: "访问令牌（可选）",
                icon: "key.fill",
                placeholder: "Direct 模式必填",
                text: $manualToken,
                isSecure: true
            )

            Button {
                pairManually()
            } label: {
                Label("保存并连接", systemImage: "checkmark.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(
                manualAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                    isPairing ||
                    isSearching
            )
        }
        .padding(18)
        .glassCard()
    }

    // MARK: - Help

    private var helpCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "info.circle.fill")
                    .foregroundStyle(AppTheme.accent)
                Text("配对说明")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
            }
            TipRow(
                icon: "key.fill",
                title: "设备码是什么",
                detail: "TailRemote 官方主机没有硬件序列号配对；这里的“硬件码 / 设备码”是主机在 Direct 模式生成的访问令牌。"
            )
            TipRow(
                icon: "wifi",
                title: "同一局域网",
                detail: "主机和 iPhone 需要连接同一个 Wi-Fi；首次访问会请求“本地网络”权限。"
            )
            TipRow(
                icon: "lock.fill",
                title: "凭据只存本机",
                detail: "访问令牌保存在钥匙串；连接时由主机写入 HttpOnly Cookie，不上传第三方服务器。"
            )
        }
        .padding(18)
        .glassCard()
    }

    // MARK: - Pairing actions

    private func startCodeSearch() {
        let token = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else {
            errorText = "请输入主机访问令牌（设备码）。"
            Haptics.warning()
            return
        }
        guard let port = Int(codePort.trimmingCharacters(in: .whitespaces)),
              (1...65535).contains(port) else {
            errorText = "端口无效，应为 1–65535。"
            Haptics.warning()
            return
        }

        errorText = nil
        searchTask?.cancel()
        isSearching = true
        scannedCount = 0
        candidateCount = 0

        searchTask = Task { @MainActor in
            let found = await LANDiscovery.findHost(token: token, port: port) { scanned, total in
                scannedCount = scanned
                candidateCount = total
            }

            guard !Task.isCancelled else {
                isSearching = false
                return
            }

            isSearching = false
            searchTask = nil

            if let found {
                let now = Date()
                let host = Host(
                    id: UUID(),
                    name: found.name,
                    scheme: "http",
                    address: found.address,
                    port: port,
                    token: token,
                    createdAt: now,
                    lastUsed: now
                )
                Haptics.success()
                onPaired(host)
            } else {
                Haptics.warning()
                errorText = "没有在局域网找到接受该设备码的主机。请确认主机已开启“局域网 / Direct”模式、手机和主机在同一个 Wi-Fi、系统已允许本应用访问本地网络、访问令牌没有更换，以及端口 \(port) 可达。也可以改用扫码，或手动填写主机 IP。"
            }
        }
    }

    private func pairFromLink() {
        let raw = linkText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let host = Host.parseShareURL(raw) else {
            errorText = "无法解析这个链接。请粘贴 TailRemote 主机显示的 http(s) 分享链接。"
            Haptics.warning()
            return
        }
        errorText = nil
        pair(host)
    }

    private func pairManually() {
        let rawAddress = manualAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rawAddress.isEmpty else {
            errorText = "请输入主机 IP 或链接。"
            Haptics.warning()
            return
        }

        if rawAddress.contains("://") {
            guard let host = Host.parseShareURL(rawAddress) else {
                errorText = "无法解析这个地址。"
                Haptics.warning()
                return
            }
            errorText = nil
            pair(host)
            return
        }

        let token = manualToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let port = Int(manualPort.trimmingCharacters(in: .whitespaces)),
              (1...65535).contains(port) else {
            errorText = "端口无效，应为 1–65535。"
            Haptics.warning()
            return
        }

        errorText = nil
        let now = Date()
        pair(
            Host(
                id: UUID(),
                name: rawAddress,
                scheme: "http",
                address: rawAddress,
                port: port,
                token: token,
                createdAt: now,
                lastUsed: now
            )
        )
    }

    private func handleScanned(_ value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if let host = Host.parseShareURL(trimmed) {
            errorText = nil
            pair(host)
            return
        }

        if trimmed.range(of: "^[0-9a-fA-F]{16,128}$", options: .regularExpression) != nil {
            code = trimmed
            startCodeSearch()
            return
        }

        errorText = "无法识别这个二维码。请扫描 TailRemote 主机显示的分享二维码。"
        Haptics.warning()
    }

    private func pair(_ host: Host) {
        guard !isPairing else { return }
        searchTask?.cancel()
        searchTask = nil
        isSearching = false
        Task { @MainActor in
            await enrichAndPair(host)
        }
    }

    private func enrichAndPair(_ input: Host) async {
        guard !isPairing else { return }
        isPairing = true
        defer { isPairing = false }

        var host = input
        if let info = await PairingService.fetchDeviceInfo(host: host),
           let rawName = info.name?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawName.isEmpty {
            host.name = rawName
        }
        Haptics.success()
        onPaired(host)
    }
}
