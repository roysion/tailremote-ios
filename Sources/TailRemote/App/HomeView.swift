import SwiftUI
import UIKit

struct HomeView: View {
    @EnvironmentObject private var store: HostStore
    @EnvironmentObject private var updates: UpdateManager
    @Environment(\.scenePhase) private var scenePhase

    @State private var showPairing = false
    @State private var pairingMode: PairingMode = .scan
    @State private var pendingHost: Host?
    @State private var activeHost: Host?
    @State private var showSettings = false
    @State private var renameTarget: Host?
    @State private var renameText = ""
    @State private var tokenTarget: Host?
    @State private var tokenText = ""
    @State private var isUpdatingToken = false

    var body: some View {
        ZStack {
            AuroraBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    header
                    heroCard
                    quickActions

                    if store.hosts.isEmpty {
                        onboardingCard
                    } else {
                        devicesSection
                    }

                    footer
                }
                .padding(.horizontal, 20)
                .padding(.top, 6)
                .padding(.bottom, 140)
            }
            .refreshable {
                await store.refreshStatuses()
            }
        }
        .overlay(alignment: .bottom) {
            if updates.showsUpdateCard {
                UpdateFloatingCard()
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .overlay {
            if isUpdatingToken {
                BlockingLoadingOverlay(title: "正在更新设备码…")
            }
        }
        .animation(
            .spring(response: 0.5, dampingFraction: 0.84),
            value: updates.showsUpdateCard
        )
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showPairing, onDismiss: openPendingHost) {
            PairingView(initialMode: pairingMode) { host in
                // Ignore a late pairing result (for example a QR callback that
                // fires after this sheet was already cancelled).
                guard showPairing else { return }
                pendingHost = store.upsert(host)
                showPairing = false
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(store)
                .environmentObject(updates)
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
        .alert("更新设备码", isPresented: tokenPresented) {
            TextField("新的访问令牌", text: $tokenText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
            Button("取消", role: .cancel) {
                tokenTarget = nil
            }
            Button("保存") {
                if let target = tokenTarget {
                    let trimmed = tokenText.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        isUpdatingToken = true
                        Task { @MainActor in
                            await WebCookieStore.clearCookies(for: target)
                            store.updateToken(target, token: trimmed)
                            isUpdatingToken = false
                            await store.refreshStatuses()
                        }
                    }
                }
                tokenTarget = nil
            }
        } message: {
            if let target = tokenTarget {
                Text("当前设备码指纹：\(target.tokenFingerprint)。保存后下次连接使用新令牌。")
            }
        }
        .task {
            await store.refreshStatusesIfNeeded()
        }
        .task {
            await updates.checkOnLaunchIfNeeded()
        }
        .onChange(of: scenePhase) { phase in
            guard phase == .active else { return }
            Task { await store.refreshStatusesIfNeeded() }
        }
        .onChange(of: activeHost) { host in
            guard host == nil else { return }
            Task { await store.refreshStatusesIfNeeded(minInterval: 5) }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            BrandBadge(size: 40)

            VStack(alignment: .leading, spacing: 1) {
                Text("TailRemote")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("局域网远程桌面")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AppTheme.textTertiary)
            }

            Spacer()

            Button {
                Haptics.impact()
                showSettings = true
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.9))
                        .frame(width: 40, height: 40)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.09), lineWidth: 1))

                    if updates.hasAvailableUpdate {
                        Circle()
                            .fill(AppTheme.accent)
                            .frame(width: 8, height: 8)
                            .overlay(Circle().stroke(Color.black.opacity(0.6), lineWidth: 1))
                            .offset(x: 1, y: -1)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("设置")
        }
    }

    // MARK: - Hero

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("把桌面装进口袋")
                        .font(.system(size: 27, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("同一 Wi-Fi 直连，点对点传输，无需账号或云端。")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 6)

                ZStack {
                    Circle()
                        .fill(AppTheme.accent.opacity(0.14))
                        .frame(width: 88, height: 88)
                    Circle()
                        .stroke(AppTheme.accent.opacity(0.22), lineWidth: 1)
                        .frame(width: 88, height: 88)
                    Image(systemName: "display")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                }
            }

            HStack(spacing: 8) {
                MiniChip(icon: "wifi", text: "局域网")
                MiniChip(icon: "lock.shield.fill", text: "点对点")
                MiniChip(icon: "bolt.fill", text: "低延迟")
            }

            Button {
                openPairing(.scan)
            } label: {
                Label("添加主机", systemImage: "plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(20)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(Color.white.opacity(0.05))
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                AppTheme.accent.opacity(0.20),
                                Color.clear,
                                AppTheme.accentBlue.opacity(0.09)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.18), Color.white.opacity(0.04)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(0.30), radius: 24, x: 0, y: 14)
    }

    // MARK: - Quick actions

    private var quickActions: some View {
        HStack(spacing: 12) {
            QuickActionCard(icon: "qrcode.viewfinder", title: "扫码", tint: AppTheme.accent) {
                openPairing(.scan)
            }
            QuickActionCard(icon: "key.fill", title: "设备码", tint: AppTheme.accentBlue) {
                openPairing(.code)
            }
            QuickActionCard(icon: "square.and.pencil", title: "手动", tint: AppTheme.accentPurple) {
                openPairing(.manual)
            }
        }
    }

    // MARK: - Devices

    private var devicesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                AppSectionTitle(
                    title: "已配对设备",
                    subtitle: "\(store.hosts.count) 台主机 · 点按即可连接"
                )
                Spacer()
                Button {
                    Haptics.impact()
                    Task { await store.refreshStatuses() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.75))
                        .frame(width: 34, height: 34)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.08), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("刷新在线状态")
            }

            ForEach(store.hosts) { host in
                HostCard(
                    host: host,
                    status: store.statuses[host.id] ?? .unknown,
                    onConnect: { connect(host) },
                    onRename: {
                        renameTarget = host
                        renameText = host.name
                    },
                    onUpdateToken: {
                        tokenTarget = host
                        tokenText = ""
                    },
                    onCopyAddress: {
                        UIPasteboard.general.string = host.displayAddress
                        Haptics.impact()
                    },
                    onDelete: {
                        store.remove(host)
                    }
                )
            }

            if let error = store.lastPersistenceError {
                NoticeBanner(icon: "exclamationmark.triangle.fill", message: error)
            }
        }
    }

    private var onboardingCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                AppSectionTitle(title: "三步开始", subtitle: "连接第一台主机")
                Spacer()
                MiniChip(icon: "sparkles", text: "新手指引")
            }
            StepRow(
                number: 1,
                title: "在电脑上开启 Direct 模式",
                detail: "主机面板切换到“局域网 / Direct”，二维码和访问令牌会显示出来。"
            )
            StepRow(
                number: 2,
                title: "连接同一个 Wi-Fi",
                detail: "手机与主机需要在同一局域网；也可以使用 Tailscale HTTPS 链接。"
            )
            StepRow(
                number: 3,
                title: "扫码或输入设备码",
                detail: "扫码最快；也可以输入访问令牌，让 App 自动找到主机。"
            )
        }
        .padding(18)
        .glassCard()
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Text("主机需开启局域网 / Direct 模式")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(AppTheme.textTertiary)
            Text("非官方 iOS 客户端 · AGPL-3.0")
                .font(.system(size: 9))
                .foregroundStyle(AppTheme.textTertiary.opacity(0.75))
        }
        .padding(.top, 4)
    }

    // MARK: - Actions

    private func openPairing(_ mode: PairingMode) {
        Haptics.impact()
        pendingHost = nil
        pairingMode = mode
        showPairing = true
    }

    private func connect(_ host: Host) {
        Haptics.impact()
        store.touch(host)
        activeHost = host
    }

    private func openPendingHost() {
        guard let host = pendingHost else { return }
        pendingHost = nil
        activeHost = host
    }

    private var renamePresented: Binding<Bool> {
        Binding(
            get: { renameTarget != nil },
            set: { presented in
                if !presented { renameTarget = nil }
            }
        )
    }

    private var tokenPresented: Binding<Bool> {
        Binding(
            get: { tokenTarget != nil },
            set: { presented in
                if !presented { tokenTarget = nil }
            }
        )
    }
}

private struct QuickActionCard: View {
    let icon: String
    let title: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 9) {
                IconTile(systemName: icon, tint: tint, size: 40)
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.86))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .glassCard(cornerRadius: 20)
        }
        .buttonStyle(.plain)
    }
}

private struct HostCard: View {
    let host: Host
    let status: HostConnectionStatus
    let onConnect: () -> Void
    let onRename: () -> Void
    let onUpdateToken: () -> Void
    let onCopyAddress: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onConnect) {
                HStack(spacing: 13) {
                    IconTile(systemName: "display", tint: statusTint, size: 46)

                    VStack(alignment: .leading, spacing: 5) {
                        Text(host.name)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(host.displayAddress)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                        HStack(spacing: 8) {
                            HostStatusBadge(status: status)
                            Text(host.lastUsedDescription)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(AppTheme.textTertiary)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            Menu {
                Button {
                    onConnect()
                } label: {
                    Label("连接", systemImage: "play.fill")
                }
                Button {
                    onRename()
                } label: {
                    Label("重命名", systemImage: "pencil")
                }
                if !host.token.isEmpty {
                    Button {
                        onUpdateToken()
                    } label: {
                        Label("更新设备码", systemImage: "key.fill")
                    }
                }
                Button {
                    onCopyAddress()
                } label: {
                    Label("复制地址", systemImage: "doc.on.doc")
                }
                Divider()
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("删除", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.7))
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.06), in: Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.08), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("设备操作")
        }
        .padding(14)
        .glassCard(cornerRadius: 22)
    }

    private var statusTint: Color {
        switch status {
        case .online:
            return AppTheme.online
        case .offline:
            return Color.white.opacity(0.48)
        case .checking, .unknown:
            return AppTheme.accent
        }
    }
}
