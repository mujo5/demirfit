import SwiftUI
import UIKit

enum DemirTheme {
    // Apple Fitness+ × Whoop Pure OLED Palette
    static let bgCanvas = Color.black                                        // #000000
    static let surface = Color(red: 0.071, green: 0.071, blue: 0.082)        // #121215 matte carbon
    static let surfaceElevated = Color(red: 0.118, green: 0.118, blue: 0.133) // #1E1E22
    static let hairline = Color.white.opacity(0.08)

    // Apple Fitness Volt Green Accent
    static let accent = Color(red: 0.651, green: 1.0, blue: 0.0)             // #A6FF00
    static let accentSoft = Color(red: 0.651, green: 1.0, blue: 0.0).opacity(0.14)
    static let warning = Color(red: 1.00, green: 0.624, blue: 0.039)         // #FF9F0A
    static let danger = Color(red: 1.00, green: 0.271, blue: 0.227)          // #FF453A
    static let neutralText = Color(red: 0.96, green: 0.96, blue: 0.97)       // #F5F5F7
    static let secondaryText = Color(red: 0.56, green: 0.56, blue: 0.58)     // #8E8E93

    static let crispSpring = Animation.spring(response: 0.28, dampingFraction: 0.78)

    static func metricFont(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }

    static func hapticLight() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func hapticMedium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func hapticSuccess() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

struct DemirCard<Content: View>: View {
    var padding: CGFloat = 16
    var cornerRadius: CGFloat = 18
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            content()
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DemirTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(DemirTheme.hairline, lineWidth: 1)
        )
    }
}

struct DemirCircularRing: View {
    let progress: Double // 0...1
    let valueText: String
    var subtitle: String = ""
    var tint: Color = DemirTheme.accent
    var size: CGFloat = 72
    var lineWidth: CGFloat = 7

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(max(0, min(1, progress))))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.45, dampingFraction: 0.82), value: progress)

            VStack(spacing: 0) {
                Text(valueText)
                    .font(DemirTheme.metricFont(size * 0.29, weight: .bold))
                    .foregroundStyle(DemirTheme.neutralText)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: max(8, size * 0.125), weight: .semibold))
                        .foregroundStyle(DemirTheme.secondaryText)
                }
            }
        }
        .frame(width: size, height: size)
    }
}

struct DemirPrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    var minHeight: CGFloat = 52
    let action: () -> Void

    var body: some View {
        Button {
            DemirTheme.hapticMedium()
            action()
        } label: {
            HStack(spacing: 8) {
                if let img = systemImage {
                    Image(systemName: img)
                        .font(.subheadline.weight(.bold))
                }
                Text(title)
                    .font(.body.weight(.bold))
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: minHeight)
            .background(DemirTheme.accent)
            .foregroundStyle(.black)
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .buttonStyle(DemirPressScaleStyle())
    }
}

struct DemirPressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(DemirTheme.crispSpring, value: configuration.isPressed)
    }
}

struct DemirChip: View {
    let label: String
    let isSelected: Bool
    var action: (() -> Void)? = nil

    var body: some View {
        Group {
            if let action = action {
                Button {
                    DemirTheme.hapticLight()
                    action()
                } label: { chipBody }
            } else {
                chipBody
            }
        }
    }

    private var chipBody: some View {
        Text(label)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(isSelected ? DemirTheme.accent : DemirTheme.surfaceElevated)
            .foregroundStyle(isSelected ? .black : DemirTheme.neutralText)
            .clipShape(Capsule())
    }
}
