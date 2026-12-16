import AVFoundation
import SwiftUI
import UIKit

struct QRScannerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onCode: (String) -> Void
    @State private var scanLineDown = false

    var body: some View {
        ZStack {
            QRScannerView { value in
                Haptics.success()
                dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    onCode(value)
                }
            }
            .ignoresSafeArea()

            VStack(spacing: 18) {
                Spacer()

                ZStack {
                    Image(systemName: "viewfinder")
                        .font(.system(size: 250, weight: .ultraLight))
                        .foregroundStyle(Color.white.opacity(0.9))

                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [Color.clear, AppTheme.accent, Color.clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: 210, height: 2)
                        .shadow(color: AppTheme.accent, radius: 6)
                        .offset(y: scanLineDown ? 104 : -104)
                }
                .frame(width: 270, height: 270)

                Spacer()

                VStack(spacing: 8) {
                    Text("将二维码放入框内")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("二维码内容通常是 http://主机IP:7444/?token=...")
                        .font(.caption2)
                        .foregroundStyle(Color.white.opacity(0.55))
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(
                    .ultraThinMaterial,
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(0.10), lineWidth: 1)
                )
                .padding(.bottom, 26)
            }
            .allowsHitTesting(false)

            VStack {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("扫描主机二维码")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("对准主机面板上的分享二维码")
                            .font(.caption)
                            .foregroundStyle(Color.white.opacity(0.7))
                    }

                    Spacer()

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().stroke(Color.white.opacity(0.12), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭")
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)

                Spacer()
            }
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                scanLineDown.toggle()
            }
        }
    }
}

struct QRScannerView: UIViewControllerRepresentable {
    let onCode: (String) -> Void

    func makeUIViewController(context: Context) -> QRScannerViewController {
        let controller = QRScannerViewController()
        controller.onCode = { value in
            DispatchQueue.main.async {
                onCode(value)
            }
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: QRScannerViewController, context: Context) {}
}

final class QRScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?

    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.roysion.tailremote.qr")
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var statusLabel: UILabel?
    private var isConfigured = false
    private var didDeliver = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configure()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self else { return }
                    if granted {
                        self.configure()
                    } else {
                        self.showMessage("需要相机权限才能扫描主机二维码。请在“设置 → TailRemote”中允许使用相机。")
                    }
                }
            }
        default:
            showMessage("需要相机权限才能扫描主机二维码。请在“设置 → TailRemote”中允许使用相机。")
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if isConfigured {
            sessionQueue.async { [weak self] in
                self?.session.startRunning()
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if isConfigured {
            sessionQueue.async { [weak self] in
                self?.session.stopRunning()
            }
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    private func configure() {
        guard !isConfigured else { return }
        guard let device = AVCaptureDevice.default(for: .video) else {
            showMessage("此设备没有可用的摄像头。")
            return
        }

        do {
            let input = try AVCaptureDeviceInput(device: device)
            session.beginConfiguration()
            session.sessionPreset = .high
            if session.canAddInput(input) {
                session.addInput(input)
            }

            let output = AVCaptureMetadataOutput()
            guard session.canAddOutput(output) else {
                session.commitConfiguration()
                showMessage("无法初始化二维码扫描。")
                return
            }
            session.addOutput(output)
            output.setMetadataObjectsDelegate(self, queue: .main)

            guard output.availableMetadataObjectTypes.contains(.qr) else {
                session.commitConfiguration()
                showMessage("当前摄像头不支持二维码扫描。")
                return
            }
            output.metadataObjectTypes = [.qr]
            session.commitConfiguration()

            let layer = AVCaptureVideoPreviewLayer(session: session)
            layer.videoGravity = .resizeAspectFill
            layer.frame = view.bounds
            view.layer.addSublayer(layer)
            previewLayer = layer
            isConfigured = true

            sessionQueue.async { [weak self] in
                self?.session.startRunning()
            }
        } catch {
            showMessage("无法打开摄像头：\(error.localizedDescription)")
        }
    }

    private func showMessage(_ message: String) {
        guard statusLabel == nil else { return }
        let label = UILabel()
        label.numberOfLines = 0
        label.textAlignment = .center
        label.textColor = .white
        label.font = .preferredFont(forTextStyle: .body)
        label.text = message
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 28),
            label.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -28)
        ])
        statusLabel = label
    }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard !didDeliver,
              let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              object.type == .qr,
              let value = object.stringValue,
              !value.isEmpty else {
            return
        }
        didDeliver = true
        sessionQueue.async { [weak self] in
            self?.session.stopRunning()
        }
        onCode?(value)
    }
}
