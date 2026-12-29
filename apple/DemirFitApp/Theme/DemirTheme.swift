import SwiftUI
import UIKit

enum DemirTheme {
    // OLED Obsidian Palette
    static let bgCanvas = Color(red: 0.02, green: 0.028, blue: 0.048)       // #05070C
    static let cardSurface = Color(red: 0.055, green: 0.070, blue: 0.110)   // #0E121C
    static let cardElevated = Color(red: 0.082, green: 0.106, blue: 0.157)  // #151B28
    static let borderStroke = Color.white.opacity(0.08)
    static let borderSheen = Color.white.opacity(0.14)

    // Athletic High-Contrast Accents
    static let emerald = Color(red: 0.18, green: 0.85, blue: 0.59)          // #2ED996
    static let teal = Color(red: 0.08, green: 0.72, blue: 0.65)             // #14B8A6
    static let coral = Color(red: 1.00, green: 0.30, blue: 0.43)            // #FF4D6D
    static let amber = Color(red: 0.96, green: 0.62, blue: 0.04)            // #F59E0B
    static let cyan = Color(red: 0.22, green: 0.74, blue: 0.97)             // #38BDF8

    static let primaryGradient = LinearGradient(
        colors: [emerald, teal],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let heroGradient = LinearGradient(
        colors: [
            Color(red: 0.07, green: 0.16, blue: 0.16),
            Color(red: 0.055, green: 0.070, blue: 0.115),
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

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
    var accentGlow: Color? = nil
    var useHeroGradient: Bool = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            content()
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Group {
                if useHeroGradient {
                    DemirTheme.heroGradient
                } else {
                    DemirTheme.cardSurface
                }
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(
                    accentGlow?.opacity(0.32) ?? DemirTheme.borderStroke,
                    lineWidth: 1
                )
        )
        .shadow(
            color: (accentGlow ?? .clear).opacity(0.14),
            radius: accentGlow == nil ? 0 : 12,
            x: 0,
            y: 4
        )
    }
}

struct DemirCircularRing: View {
    let progress: Double // 0...1
    let valueText: String
    var subtitle: String = ""
    var tint: Color = DemirTheme.emerald
    var size: CGFloat = 68
    var lineWidth: CGFloat = 6.5

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.10), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(max(0, min(1, progress))))
                .stroke(
                    AngularGradient(
                        colors: [tint.opacity(0.65), tint],
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.45), value: progress)

            VStack(spacing: 0) {
                Text(valueText)
                    .font(.system(size: size * 0.28, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: max(8, size * 0.13), weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
    }
}

struct DemirPrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    var tintGradient: LinearGradient = DemirTheme.primaryGradient
    let action: () -> Void

    var body: some View {
        Button {
            DemirTheme.hapticMedium()
            action()
        } label: {
            HStack(spacing: 8) {
                if let img = systemImage {
                    Image(systemName: img)
                        .font(.subheadline.bold())
                }
                Text(title)
                    .font(.subheadline.bold())
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 50)
            .background(tintGradient)
            .foregroundStyle(Color(red: 0.03, green: 0.06, blue: 0.06))
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            .shadow(color: DemirTheme.emerald.opacity(0.28), radius: 10, x: 0, y: 4)
        }
    }
}

struct DemirSectionHeader: View {
    let eyebrow: String
    let title: String
    var trailingText: String? = nil
    var trailingColor: Color = DemirTheme.emerald

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text(eyebrow.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.headline.bold())
                    .foregroundStyle(.white)
            }
            Spacer()
            if let trailing = trailingText {
                Text(trailing)
                    .font(.caption2.bold())
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(trailingColor.opacity(0.16))
                    .foregroundStyle(trailingColor)
                    .clipShape(Capsule())
            }
        }
    }
}

struct DemirChip: View {
    let label: String
    let isSelected: Bool
    var color: Color = DemirTheme.emerald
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
            .font(.caption2.bold())
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(isSelected ? color.opacity(0.20) : Color.white.opacity(0.06))
            .foregroundStyle(isSelected ? color : .secondary)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(isSelected ? color.opacity(0.45) : DemirTheme.borderStroke, lineWidth: 1)
            )
    }
}
