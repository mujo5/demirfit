import DemirFitCore
import SwiftUI

struct ExerciseStageView: View {
    @ObservedObject private var photoStore = MachinePhotoStore.shared
    let exercise: Exercise
    var height: CGFloat = 330
    var showFullscreenButton: Bool = true

    @State private var mode = 0 // 0 = 3D, 1 = Fotoğraf

    var body: some View {
        let hasPhoto = photoStore.hasPhoto(for: exercise.id)
        ZStack(alignment: .top) {
            if mode == 1, hasPhoto, let uiImage = photoStore.loadImage(for: exercise.id) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: height + 50)
                    .clipped()
                    .background(Color(red: 0.04, green: 0.04, blue: 0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(DemirTheme.hairline, lineWidth: 1)
                    )
            } else {
                Exercise3DModelCard(
                    exercise: exercise,
                    height: height,
                    showFullscreenButton: showFullscreenButton
                )
            }

            if hasPhoto {
                HStack(spacing: 2) {
                    stageTogglePill("3D", selected: mode == 0) {
                        DemirTheme.hapticLight()
                        withAnimation(DemirTheme.crispSpring) { mode = 0 }
                    }
                    stageTogglePill("Fotoğraf", selected: mode == 1) {
                        DemirTheme.hapticLight()
                        withAnimation(DemirTheme.crispSpring) { mode = 1 }
                    }
                }
                .padding(3)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 0.8))
                .padding(.top, 10)
            }
        }
        .onChange(of: exercise.id) { _, _ in
            mode = 0
        }
    }

    private func stageTogglePill(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption2.weight(.bold))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(selected ? DemirTheme.accent : Color.clear)
                .foregroundStyle(selected ? .black : DemirTheme.neutralText)
                .clipShape(Capsule())
        }
    }
}
