import SwiftUI
import UIKit

struct PairingView: View {
    let onPaired: (Host) -> Void

    @Environment(\.dismiss) private var dismiss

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

    var body: some View {
        NavigationStack {
            Form {
                codeSection
                linkSection
                manualSection
                if let errorText {
                    errorSection(errorText)
                }
                helpSection
            }
            .navigationTitle("配对主机")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .interactiveDismissDisabled(isPairing)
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
                    ZStack {
                        Color.black.opacity(0.45).ignoresSafeArea()
                        VStack(spacing: 12) {
                            ProgressView()
                            Text("正在配对…")
                                .font(.callout)
                                .foregroundStyle(.white)
                        }
                        .padding(22)
                        .background(
                            Color(red: 0.1, green: 0.1, blue: 0.12),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                        )
                    }
                }
            }
            .onDisappear {
                searchTask?.cancel()
            }
        }
    }

    // MARK: - Sections

    private var codeSection: some View {
        Section {
            TextField("访问令牌（设备码）", text: $code)
                .font(.system(.body, design: .monospaced))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .keyboardType(.asciiCapable)
                .privacySensitive()

            HStack {
                Text("端口")
                Spacer()
                TextField("7444", text: $codePort)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 90)
            }

            Button {
                startCodeSearch()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                    Text(isSearching ? "正在查找局域网主机…" : "在局域网查找并配对")
                }
            }
            .disabled(isSearching || isPairing)

            if isSearching {
                VStack(alignment: .leading, spacing: 8) {
                    if candidateCount > 0 {
                        ProgressView(
                            value: Double(scannedCount),
                            total: Double(max(candidateCount, 1))
                        )
                        Text("已扫描 \(scannedCount) / \(candidateCount) 个地址")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("正在获取本机局域网地址…")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Button("停止搜索") {
                        searchTask?.cancel()
                        searchTask = nil
                        isSearching = false
                    }
                    .font(.caption.weight(.semibold))
                }
            }
        } header: {
            Text("设备码配对")
        } footer: {
            Text("在电脑端 TailRemote 中开启“局域网 / Direct”模式，复制它显示的访问令牌（分享链接里 token= 后面那段）。输入后会扫描当前 Wi-Fi 的 /24 网段，自动找到接受这个设备码的主机。")
        }
    }

    private var linkSection: some View {
        Section {
            Button {
                showScanner = true
            } label: {
                Label("扫描主机二维码", systemImage: "qrcode.viewfinder")
            }
            .disabled(isPairing || isSearching)

            HStack(spacing: 8) {
                TextField("粘贴主机分享链接", text: $linkText)
                    .font(.system(.footnote, design: .monospaced))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .keyboardType(.URL)
                    .privacySensitive()

                Button("粘贴") {
                    if let string = UIPasteboard.general.string {
                        linkText = string
                    }
                }
                .font(.footnote.weight(.semibold))
                .buttonStyle(.bordered)
            }

            Button("解析链接并配对") {
                pairFromLink()
            }
            .disabled(
                linkText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                    isPairing ||
                    isSearching
            )
        } header: {
            Text("扫码 / 分享链接")
        } footer: {
            Text("主机界面会显示二维码和分享链接，里面包含 IP、端口和访问令牌。Tailscale 的 https 链接也可以直接粘贴。")
        }
    }

    private var manualSection: some View {
        Section {
            TextField("主机局域网 IP（例如 192.168.1.20）", text: $manualAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .keyboardType(.numbersAndPunctuation)

            HStack {
                Text("端口")
                Spacer()
                TextField("7444", text: $manualPort)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 90)
            }

            SecureField("访问令牌（Direct 模式必填）", text: $manualToken)
                .font(.system(.body, design: .monospaced))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .privacySensitive()

            Button("保存并连接") {
                pairManually()
            }
            .disabled(
                manualAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                    isPairing ||
                    isSearching
            )
        } header: {
            Text("手动填写")
        } footer: {
            Text("已知主机 IP 时使用。若填写完整的 http(s) 链接会自动按链接解析；Tailscale HTTPS 主机请用上方的“分享链接”。")
        }
    }

    private func errorSection(_ message: String) -> some View {
        Section {
            Label {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
            }
        }
    }

    private var helpSection: some View {
        Section("说明") {
            PairingInfoRow(
                icon: "key.fill",
                title: "设备码是什么",
                detail: "TailRemote 官方主机没有独立的硬件序列号配对；这里的“硬件码 / 设备码”是主机在 Direct 局域网模式生成的访问令牌。"
            )
            PairingInfoRow(
                icon: "wifi",
                title: "必须同一局域网",
                detail: "主机和 iPhone 需要连接同一个 Wi-Fi 或局域网。首次访问局域网会请求“本地网络”权限。"
            )
            PairingInfoRow(
                icon: "lock.fill",
                title: "凭据只存本机",
                detail: "访问令牌保存在本机钥匙串；连接时主机还会写入 HttpOnly Cookie 供查看器使用，不会上传到第三方服务器。"
            )
        }
    }

    // MARK: - Pairing actions

    private func startCodeSearch() {
        let token = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else {
            errorText = "请输入主机访问令牌（设备码）。"
            return
        }
        guard let port = Int(codePort.trimmingCharacters(in: .whitespaces)),
              (1...65535).contains(port) else {
            errorText = "端口无效，应为 1–65535。"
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
                onPaired(host)
            } else {
                errorText = "没有在局域网找到接受该设备码的主机。请确认主机已开启“局域网 / Direct”模式、手机和主机在同一个 Wi-Fi、系统已允许本应用访问本地网络、访问令牌没有更换，以及端口 \(port) 可达。也可以改用扫码，或手动填写主机 IP。"
            }
        }
    }

    private func pairFromLink() {
        let raw = linkText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let host = Host.parseShareURL(raw) else {
            errorText = "无法解析这个链接。请粘贴 TailRemote 主机显示的 http(s) 分享链接。"
            return
        }
        errorText = nil
        pair(host)
    }

    private func pairManually() {
        let rawAddress = manualAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rawAddress.isEmpty else {
            errorText = "请输入主机 IP 或链接。"
            return
        }

        if rawAddress.contains("://") {
            guard let host = Host.parseShareURL(rawAddress) else {
                errorText = "无法解析这个地址。"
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
        onPaired(host)
    }
}

private struct PairingInfoRow: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
    }
}
