import SwiftUI
import UIKit

enum AppTheme {
    static let backgroundTop = Color(red: 0.027, green: 0.035, blue: 0.055)
    static let backgroundMiddle = Color(red: 0.024, green: 0.055, blue: 0.090)
    static let backgroundBottom = Color(red: 0.020, green: 0.040, blue: 0.065)

    static let accent = Color(red: 0.176, green: 0.831, blue: 0.749)
    static let accentBlue = Color(red: 0.376, green: 0.647, blue: 0.980)
    static let accentPurple = Color(red: 0.545, green: 0.361, blue: 0.965)
    static let online = Color(red: 0.290, green: 0.870, blue: 0.500)
    static let warning = Color(red: 1.000, green: 0.690, blue: 0.290)
    static let danger = Color(red: 1.000, green: 0.360, blue: 0.360)

    static let textSecondary = Color.white.opacity(0.64)
    static let textTertiary = Color.white.opacity(0.40)
    static let cardStroke = Color.white.opacity(0.09)
    static let hairline = Color.white.opacity(0.06)

    static let cornerRadius: CGFloat = 24
}

struct AuroraBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    AppTheme.backgroundTop,
                    AppTheme.backgroundMiddle,
                    AppTheme.backgroundBottom
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            Circle()
                .fill(AppTheme.accent.opacity(0.16))
                .frame(width: 430, height: 430)
                .blur(radius: 130)
                .offset(x: 150, y: -280)

            Circle()
                .fill(AppTheme.accentBlue.opacity(0.12))
                .frame(width: 380, height: 380)
                .blur(radius: 120)
                .offset(x: -180, y: 260)
        }
        .ignoresSafeArea()
    }
}

struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = AppTheme.cornerRadius

    func body(content: Content) -> some View {
        content
            .background(
                .ultraThinMaterial,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(AppTheme.cardStroke, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 22, x: 0, y: 12)
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = AppTheme.cornerRadius) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius))
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color = AppTheme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Color(red: 0.02, green: 0.06, blue: 0.07))
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .background(
                LinearGradient(
                    colors: [tint, tint.opacity(0.78)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.white.opacity(0.18), lineWidth: 1)
            )
            .shadow(color: tint.opacity(0.32), radius: 16, x: 0, y: 8)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Color.white.opacity(0.86))
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .background(
                Color.white.opacity(0.07),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.70 : 1)
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

@MainActor
enum Haptics {
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred()
    }

    static func success() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    }

    static func warning() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.warning)
    }
}
