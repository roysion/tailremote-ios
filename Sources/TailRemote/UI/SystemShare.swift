import UIKit

/// Presents the system share sheet from the top-most view controller so it
/// works from the home screen, the settings sheet, or any other presentation.
enum SystemShare {
    @MainActor
    @discardableResult
    static func present(fileURL: URL) -> Bool {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return false }

        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }),
            let window = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first,
            let root = window.rootViewController else {
            return false
        }

        var top = root
        while let presented = top.presentedViewController {
            if presented is UIActivityViewController { return true }
            top = presented
        }

        let controller = UIActivityViewController(
            activityItems: [fileURL],
            applicationActivities: nil
        )
        controller.excludedActivityTypes = [
            .addToReadingList,
            .markupAsPDF,
            .print,
            .assignToContact
        ]

        if let popover = controller.popoverPresentationController {
            popover.sourceView = top.view
            popover.sourceRect = CGRect(
                x: top.view.bounds.midX,
                y: top.view.bounds.maxY - 80,
                width: 0,
                height: 0
            )
            popover.permittedArrowDirections = [.down]
        }

        top.present(controller, animated: true)
        return true
    }
}
