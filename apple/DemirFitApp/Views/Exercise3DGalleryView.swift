import DemirFitCore
import SwiftUI

struct Exercise3DGalleryView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: AppStore
    @ObservedObject private var photoStore = MachinePhotoStore.shared

    @State private var muscleFilter = "all"
    @State private var selectedExercise: Exercise?

    private var filtered: [Exercise] {
        store.catalog.exercises.filter { ex in
            muscleFilter == "all" || ex.primaryMuscles.contains(muscleFilter)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            DemirChip(label: "Tümü (\(store.catalog.exercises.count))", isSelected: muscleFilter == "all") {
                                muscleFilter = "all"
                            }
                            ForEach(MuscleCatalog.labelsTR.keys.sorted(), id: \.self) { m in
                                DemirChip(label: MuscleCatalog.labelsTR[m] ?? m, isSelected: muscleFilter == m) {
                                    muscleFilter = m
                                }
                            }
                        }
                    }

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(filtered) { ex in
                            let eqName = store.catalog.equipmentById[ex.equipmentId]?.name ?? ex.equipmentId
                            let hasPhoto = photoStore.hasPhoto(for: ex.id)
                            let hasNote = !(store.exerciseNotes[ex.id]?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
                            let primaryLabel = ex.primaryMuscles.first.flatMap { MuscleCatalog.labelsTR[$0] } ?? ""

                            Button {
                                DemirTheme.hapticLight()
                                selectedExercise = ex
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Image(systemName: "cube.transparent")
                                            .font(.title3)
                                            .foregroundStyle(DemirTheme.accent)
                                        Spacer()
                                        if hasPhoto {
                                            Image(systemName: "camera.fill")
                                                .font(.caption2)
                                                .foregroundStyle(DemirTheme.accent)
                                        }
                                        if hasNote {
                                            Image(systemName: "pin.fill")
                                                .font(.caption2)
                                                .foregroundStyle(DemirTheme.secondaryText)
                                        }
                                    }

                                    Text(ex.name)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(DemirTheme.neutralText)
                                        .multilineTextAlignment(.leading)
                                        .lineLimit(2)

                                    Spacer(minLength: 0)

                                    Text(eqName)
                                        .font(.caption2)
                                        .foregroundStyle(DemirTheme.secondaryText)
                                        .lineLimit(1)

                                    if !primaryLabel.isEmpty {
                                        Text(primaryLabel)
                                            .font(.caption2.weight(.medium))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(DemirTheme.surfaceElevated)
                                            .foregroundStyle(DemirTheme.neutralText)
                                            .clipShape(Capsule())
                                    }
                                }
                                .padding(12)
                                .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
                                .background(DemirTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(DemirTheme.hairline, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
            }
            .background(DemirTheme.bgCanvas.ignoresSafeArea())
            .navigationTitle("3D Denetim Galerisi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
            .sheet(item: $selectedExercise) { ex in
                Exercise3DFullscreenSheet(exercise: ex)
            }
        }
        .preferredColorScheme(.dark)
    }
}
