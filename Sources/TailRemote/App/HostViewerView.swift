import AVFoundation
import SwiftUI
import UIKit

enum ViewerLoadState: Equatable {
    case loading
    case loaded
    case failed(String)
}

struct HostViewerView: View {
    let host: Host

    @Environment(\.dismiss) private var dismiss

    @State private var loadState: ViewerLoadState = .loading
    @State private var reloadToken = 0

    var body: some View {
        VStack(spacing: 0) {
            topBar

            ZStack {
                RemoteWebView(
                    host: host,
                    reloadToken: reloadToken,
                    state: $loadState
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea(edges: .bottom)

                overlay
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear {
            configureAudio()
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            try? AVAudioSession.sharedInstance().setActive(
                false,
                options: .notifyOthersOnDeactivation
            )
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                Haptics.impact()
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.10), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("返回设备列表")

            VStack(spacing: 1) {
                Text(host.name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(host.displayAddress)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(Color.white.opacity(0.5))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)

            Button {
                Haptics.impact()
                loadState = .loading
                reloadToken += 1
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.10), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("重新连接")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(red: 0.04, green: 0.04, blue: 0.05).opacity(0.94))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(AppTheme.hairline)
                .frame(height: 1)
        }
    }

    @ViewBuilder
    private var overlay: some View {
        switch loadState {
        case .loading:
            loadingOverlay
        case .loaded:
            EmptyView()
        case .failed(let message):
            failureOverlay(message)
        }
    }

    private var loadingOverlay: some View {
        ZStack {
            Color.black

            VStack(spacing: 14) {
                BrandBadge(size: 64)
                ProgressView()
                    .controlSize(.large)
                    .tint(.white)
                Text("正在连接 \(host.name)…")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.white)
                Text("首次连接请在系统弹窗中允许“本地网络”。")
                    .font(.caption)
                    .foregroundStyle(Color.white.opacity(0.5))
                    .multilineTextAlignment(.center)
            }
            .padding(24)
        }
    }

    private func failureOverlay(_ message: String) -> some View {
        ZStack {
            Color(red: 0.04, green: 0.04, blue: 0.05)

            VStack(spacing: 14) {
                IconTile(systemName: "wifi.exclamationmark", tint: AppTheme.warning, size: 60)
                Text("连接主机失败")
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(Color.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                NoticeBanner(
                    icon: "info.circle.fill",
                    message: "请确认：主机已开启“局域网 / Direct”模式；手机与主机在同一个 Wi-Fi；访问令牌没有更换；系统已允许本应用访问本地网络。",
                    tint: AppTheme.accent
                )
                HStack(spacing: 10) {
                    Button("返回") {
                        Haptics.impact()
                        dismiss()
                    }
                    .buttonStyle(SecondaryButtonStyle())

                    Button("重试") {
                        Haptics.impact()
                        loadState = .loading
                        reloadToken += 1
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(24)
            .frame(maxWidth: 380)
        }
    }

    private func configureAudio() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.allowAirPlay])
        try? session.setActive(true)
    }
}
