import SwiftUI

struct HostListView: View {
    @EnvironmentObject private var store: HostStore

    @State private var showPairing = false
    @State private var pendingHost: Host?
    @State private var activeHost: Host?
    @State private var renameTarget: Host?
    @State private var renameText = ""

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("TailRemote")
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            showPairing = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 17, weight: .semibold))
                        }
                        .accessibilityLabel("添加主机")
                    }
                }
                .sheet(isPresented: $showPairing, onDismiss: openPendingHost) {
                    PairingView { host in
                        pendingHost = store.upsert(host)
                        showPairing = false
                    }
                }
                .fullScreenCover(item: $activeHost) { host in
                    HostViewerView(host: host)
                }
                .alert("重命名主机", isPresented: renamePresented) {
                    TextField("主机名称", text: $renameText)
                    Button("取消", role: .cancel) {
                        renameTarget = nil
                    }
                    Button("保存") {
                        if let target = renameTarget {
                            store.rename(target, to: renameText)
                        }
                        renameTarget = nil
                    }
                } message: {
                    Text("名称仅保存在本机，不会修改主机端设置。")
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        if store.hosts.isEmpty {
            EmptyHostView {
                showPairing = true
            }
        } else {
            hostList
        }
    }

    private var hostList: some View {
        List {
            Section {
                ForEach(store.hosts) { host in
                    Button {
                        store.touch(host)
                        activeHost = host
                    } label: {
                        HostRow(host: host)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            store.remove(host)
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                        Button {
                            renameTarget = host
                            renameText = host.name
                        } label: {
                            Label("重命名", systemImage: "pencil")
                        }
                        .tint(.blue)
                    }
                    .contextMenu {
                        Button {
                            renameTarget = host
                            renameText = host.name
                        } label: {
                            Label("重命名", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            store.remove(host)
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
                }
            } header: {
                Text("已配对 \(store.hosts.count) 台主机")
            } footer: {
                Text("点按主机开始连接。主机需开启 TailRemote 的局域网 / Direct 模式，手机与主机在同一个 Wi-Fi。")
            }

            if let error = store.lastPersistenceError {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private var renamePresented: Binding<Bool> {
        Binding(
            get: { renameTarget != nil },
            set: { presented in
                if !presented { renameTarget = nil }
            }
        )
    }

    private func openPendingHost() {
        guard let host = pendingHost else { return }
        pendingHost = nil
        activeHost = host
    }
}

private struct HostRow: View {
    let host: Host

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color.accentColor.opacity(0.16))
                Image(systemName: "display")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 3) {
                Text(host.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(host.displayAddress)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(host.token.isEmpty ? "Tailscale 链接" : "设备码 \(host.tokenFingerprint)")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

private struct EmptyHostView: View {
    let onPair: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                ZStack {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(Color.accentColor.opacity(0.16))
                    Image(systemName: "display")
                        .font(.system(size: 38, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }
                .frame(width: 104, height: 104)

                VStack(spacing: 8) {
                    Text("还没有配对的主机")
                        .font(.title3.weight(.semibold))
                    Text("在电脑上打开 TailRemote，开启“局域网 / Direct”模式，然后扫描它显示的二维码，或输入访问令牌。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button(action: onPair) {
                    Label("配对第一台主机", systemImage: "plus.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .padding(.horizontal, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                VStack(alignment: .leading, spacing: 14) {
                    PairingTip(
                        icon: "qrcode.viewfinder",
                        title: "扫码最快",
                        detail: "主机面板上的二维码里包含 IP、端口和访问令牌。"
                    )
                    PairingTip(
                        icon: "wifi",
                        title: "同一局域网",
                        detail: "iPhone 和主机需要连接同一个 Wi-Fi；首次连接会请求“本地网络”权限。"
                    )
                    PairingTip(
                        icon: "lock.fill",
                        title: "令牌只存本机",
                        detail: "访问令牌保存在钥匙串；连接时由主机写入 HttpOnly Cookie，不上传第三方服务器。"
                    )
                }
                .padding(18)
                .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 18))
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 26)
            .padding(.top, 54)
            .padding(.bottom, 40)
        }
        .background(Color.black)
    }
}

private struct PairingTip: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 24)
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
    }
}
