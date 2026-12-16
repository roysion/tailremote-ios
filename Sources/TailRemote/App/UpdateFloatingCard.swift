import SwiftUI

struct UpdateFloatingCard: View {
    @EnvironmentObject private var updates: UpdateManager
    @State private var notesExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Capsule()
                .fill(Color.white.opacity(0.18))
                .frame(width: 36, height: 4)
                .frame(maxWidth: .infinity)

            HStack(alignment: .top, spacing: 12) {
                IconTile(systemName: iconName, tint: accentColor, size: 42)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                if !updates.phase.isBusy {
                    Button {
                        Haptics.impact()
                        updates.closeUpdateCard()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.6))
                            .frame(width: 28, height: 28)
                            .background(Color.white.opacity(0.06), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭")
                }
            }

            content
        }
        .padding(18)
        .background(
            .ultraThinMaterial,
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.38), radius: 30, x: 0, y: 16)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var content: some View {
        switch updates.phase {
        case .available(let release):
            if !release.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(release.notes.trimmingCharacters(in: .whitespacesAndNewlines))
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(notesExpanded ? 8 : 2)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(notesExpanded ? "收起" : "查看更新内容") {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            notesExpanded.toggle()
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                }
            }

            HStack(spacing: 10) {
                Button {
                    updates.startDownload()
                } label: {
                    Label("立即更新", systemImage: "arrow.down.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())

                Button("稍后") {
                    Haptics.impact()
                    updates.closeUpdateCard()
                }
                .buttonStyle(SecondaryButtonStyle())
            }

        case .downloading(let progress):
            VStack(alignment: .leading, spacing: 8) {
                ProgressView(value: min(max(progress, 0), 1), total: 1)
                    .tint(AppTheme.accent)
                HStack {
                    Text(progress > 0 ? "\(Int(progress * 100))%" : "正在连接下载服务器…")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    Button("取消") {
                        Haptics.impact()
                        updates.cancelDownload()
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                }
            }

        case .verifying:
            HStack(spacing: 10) {
                ProgressView()
                    .tint(.white)
                Text("SHA-256 校验中…")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

        case .ready:
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(AppTheme.online)
                    Text("IPA 已就绪")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                }
                HStack(spacing: 10) {
                    Button {
                        updates.shareReadyFile()
                    } label: {
                        Label("再次分享", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryButtonStyle())

                    Button("完成") {
                        updates.finishUpdate()
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }

        case .failed(let message):
            NoticeBanner(icon: "exclamationmark.triangle.fill", message: message)
            HStack(spacing: 10) {
                if updates.latestRelease?.ipaAsset != nil {
                    Button {
                        updates.startDownload()
                    } label: {
                        Label("重试下载", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                Button("关闭") {
                    updates.closeUpdateCard()
                }
                .buttonStyle(SecondaryButtonStyle())
            }

        case .idle, .checking, .upToDate:
            EmptyView()
        }
    }

    private var title: String {
        switch updates.phase {
        case .available(let release):
            return "发现新版本 \(release.displayVersion)"
        case .downloading:
            return "正在下载更新"
        case .verifying:
            return "正在校验文件"
        case .ready:
            return "下载完成"
        case .failed:
            return "更新失败"
        default:
            return "软件更新"
        }
    }

    private var subtitle: String {
        switch updates.phase {
        case .available:
            return "下载完成后会自动打开系统分享菜单，交给签名 App 安装。"
        case .downloading:
            let version = updates.latestRelease?.displayVersion ?? ""
            return version.isEmpty ? "请保持 App 在前台" : "\(version) · 请保持 App 在前台"
        case .verifying:
            return "正在验证 SHA-256，确保文件完整。"
        case .ready:
            return "已校验完成，选择签名 App 安装新版本。"
        case .failed:
            return "请重试，或稍后在设置中再次检查更新。"
        default:
            return ""
        }
    }

    private var iconName: String {
        switch updates.phase {
        case .available, .downloading:
            return "arrow.down.circle.fill"
        case .verifying:
            return "checkmark.shield.fill"
        case .ready:
            return "checkmark.seal.fill"
        case .failed:
            return "exclamationmark.triangle.fill"
        default:
            return "sparkles"
        }
    }

    private var accentColor: Color {
        switch updates.phase {
        case .available, .verifying:
            return AppTheme.accent
        case .downloading:
            return AppTheme.accentBlue
        case .ready:
            return AppTheme.online
        case .failed:
            return AppTheme.warning
        default:
            return AppTheme.accent
        }
    }
}
