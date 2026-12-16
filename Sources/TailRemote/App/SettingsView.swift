import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @EnvironmentObject private var updates: UpdateManager
    @EnvironmentObject private var store: HostStore

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        profileCard
                        updateCard
                        connectionCard
                        aboutCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
            .preferredColorScheme(.dark)
        }
    }

    // MARK: - Profile

    private var profileCard: some View {
        VStack(spacing: 12) {
            BrandBadge(size: 74)

            VStack(spacing: 3) {
                Text("TailRemote")
                    .font(.system(size: 23, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("版本 \(updates.currentVersionString)（\(updates.currentBuildString)）")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Text("非官方 iOS 客户端 · 与 TailRemote 官方无关")
                .font(.caption2)
                .foregroundStyle(AppTheme.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .glassCard()
    }

    // MARK: - Updates

    private var updateCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                IconTile(
                    systemName: "arrow.triangle.2.circlepath",
                    tint: AppTheme.accentBlue,
                    size: 40
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text("软件更新")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("当前版本 \(updates.currentVersionString)")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
                if updates.hasAvailableUpdate {
                    StatusPill(text: "有新版本", color: AppTheme.accent)
                }
            }

            updateBody

            Divider().overlay(AppTheme.hairline)

            Toggle(isOn: $updates.automaticallyChecksForUpdates) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("启动时检查更新")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white)
                    Text("通过 GitHub Releases 获取最新 IPA")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }
            .tint(AppTheme.accent)

            Button {
                Haptics.impact()
                Task { await updates.checkForUpdates() }
            } label: {
                Label("检查更新", systemImage: "arrow.clockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(!updates.canCheckForUpdates)

            Text("更新检查只向 GitHub API 请求版本信息，不会上传你的设备或主机数据。")
                .font(.caption2)
                .foregroundStyle(AppTheme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)

            if let lastCheckedAt = updates.lastCheckedAt {
                Text("上次检查：\(lastCheckedAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textTertiary)
            }
        }
        .padding(18)
        .glassCard()
    }

    @ViewBuilder
    private var updateBody: some View {
        switch updates.phase {
        case .idle:
            Text("尚未检查更新。")
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)

        case .checking:
            HStack(spacing: 8) {
                ProgressView()
                    .tint(.white)
                Text("正在检查 GitHub Releases…")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

        case .upToDate:
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(AppTheme.online)
                Text("当前已是最新版本")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

        case .available(let release):
            VStack(alignment: .leading, spacing: 10) {
                Text("发现新版本 \(release.displayVersion)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)

                if !release.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(release.notes.trimmingCharacters(in: .whitespacesAndNewlines))
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(4)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 10) {
                    Button {
                        updates.startDownload()
                    } label: {
                        Label("下载更新", systemImage: "arrow.down.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryButtonStyle())

                    Button {
                        openURL(release.htmlURL)
                    } label: {
                        Label("Release", systemImage: "arrow.up.right.square")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }

        case .downloading(let progress):
            VStack(alignment: .leading, spacing: 8) {
                ProgressView(value: min(max(progress, 0), 1), total: 1)
                    .tint(AppTheme.accent)
                HStack {
                    Text(progress > 0 ? "正在下载 \(Int(progress * 100))%" : "正在连接下载服务器…")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    Button("取消") {
                        updates.cancelDownload()
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                }
            }

        case .verifying:
            HStack(spacing: 8) {
                ProgressView()
                    .tint(.white)
                Text("正在校验 SHA-256…")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

        case .ready:
            HStack(spacing: 10) {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(AppTheme.online)
                Text("IPA 已下载并校验通过")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer()
                Button("分享") {
                    updates.shareReadyFile()
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.accent)
            }

        case .failed(let message):
            NoticeBanner(icon: "exclamationmark.triangle.fill", message: message)
        }
    }

    // MARK: - Help

    private var connectionCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: "link.circle.fill")
                    .foregroundStyle(AppTheme.accent)
                Text("连接与帮助")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .padding(.bottom, 6)

            settingsButton(
                icon: "gearshape.2.fill",
                title: "系统权限",
                subtitle: "本地网络 / 相机",
                tint: AppTheme.warning
            ) {
                openAppSettings()
            }

            Divider().overlay(AppTheme.hairline)

            settingsLink(
                icon: "book.fill",
                title: "使用说明",
                subtitle: "配对、局域网与 Tailscale",
                urlString: "https://github.com/roysion/tailremote-ios/blob/main/README.md"
            )

            Divider().overlay(AppTheme.hairline)

            settingsLink(
                icon: "checkmark.seal.fill",
                title: "签名安装指南",
                subtitle: "Sideloadly / AltStore / zsign",
                urlString: "https://github.com/roysion/tailremote-ios/blob/main/docs/SIGNING.md"
            )

            Divider().overlay(AppTheme.hairline)

            settingsLink(
                icon: "display",
                title: "TailRemote 项目主页",
                subtitle: "上游主机与协议",
                urlString: "https://github.com/LewisOrton/tailremote"
            )
        }
        .padding(18)
        .glassCard()
    }

    private func settingsButton(
        icon: String,
        title: String,
        subtitle: String,
        tint: Color = AppTheme.accent,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            SettingsRow(icon: icon, title: title, subtitle: subtitle, tint: tint)
        }
        .buttonStyle(.plain)
    }

    private func settingsLink(
        icon: String,
        title: String,
        subtitle: String,
        urlString: String
    ) -> some View {
        Button {
            if let url = URL(string: urlString) {
                openURL(url)
            }
        } label: {
            SettingsRow(icon: icon, title: title, subtitle: subtitle)
        }
        .buttonStyle(.plain)
    }

    private func openAppSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            openURL(url)
        }
    }

    // MARK: - About

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "info.circle.fill")
                    .foregroundStyle(AppTheme.accent)
                Text("关于")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
            }

            aboutRow(
                label: "版本",
                value: "\(updates.currentVersionString) (\(updates.currentBuildString))"
            )
            aboutRow(label: "已配对主机", value: "\(store.hosts.count) 台")
            aboutRow(label: "许可证", value: "AGPL-3.0")
            aboutRow(label: "更新源", value: "GitHub Releases")

            Text("本项目是非官方 iOS 客户端，与 Lewis Orton / TailRemote 官方无关。主机端保持开源，协议与上游一致。")
                .font(.caption2)
                .foregroundStyle(AppTheme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .glassCard()
    }

    private func aboutRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(Color.white.opacity(0.86))
        }
    }
}

private struct SettingsRow: View {
    let icon: String
    let title: String
    let subtitle: String
    var tint: Color = AppTheme.accent

    var body: some View {
        HStack(spacing: 12) {
            IconTile(systemName: icon, tint: tint, size: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
            }

            Spacer(minLength: 4)

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppTheme.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}
