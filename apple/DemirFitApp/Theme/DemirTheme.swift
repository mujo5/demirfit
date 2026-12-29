import SwiftUI
import UIKit

enum DemirTheme {
    // Pure Neutral OLED Hierarchy (Apple Fitness+ × Strong × Linear)
    static let bgCanvas = Color.black                                        // #000000
    static let surface = Color(red: 0.078, green: 0.078, blue: 0.094)        // #141418
    static let surfaceElevated = Color(red: 0.125, green: 0.125, blue: 0.145) // #202025
    static let hairline = Color.white.opacity(0.08)

    // Disciplined Accent Palette
    static let accent = Color(red: 0.063, green: 0.725, blue: 0.506)         // #10B981
    static let warning = Color(red: 1.00, green: 0.624, blue: 0.039)         // #FF9F0A
    static let danger = Color(red: 1.00, green: 0.271, blue: 0.227)          // #FF453A
    static let neutralText = Color(red: 0.95, green: 0.95, blue: 0.97)       // #F2F2F7
    static let secondaryText = Color(red: 0.56, green: 0.56, blue: 0.58)     // #8E8E93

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
    var cornerRadius: CGFloat = 16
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
    var size: CGFloat = 68
    var lineWidth: CGFloat = 6

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(max(0, min(1, progress))))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.35), value: progress)

            VStack(spacing: 0) {
                Text(valueText)
                    .font(.system(size: size * 0.27, weight: .semibold, design: .monospaced))
                    .foregroundStyle(DemirTheme.neutralText)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: max(8, size * 0.13), weight: .medium))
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
    let action: () -> Void

    var body: some View {
        Button {
            DemirTheme.hapticMedium()
            action()
        } label: {
            HStack(spacing: 8) {
                if let img = systemImage {
                    Image(systemName: img)
                        .font(.subheadline.weight(.semibold))
                }
                Text(title)
                    .font(.body.weight(.semibold))
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 50)
            .background(DemirTheme.accent)
            .foregroundStyle(.black)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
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
            .font(.caption.weight(.medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(isSelected ? DemirTheme.accent : DemirTheme.surfaceElevated)
            .foregroundStyle(isSelected ? .black : DemirTheme.neutralText)
            .clipShape(Capsule())
    }
}
