import DemirFitCore
import PhotosUI
import SwiftUI

struct ExerciseDetailView: View {
    @EnvironmentObject private var store: AppStore
    @ObservedObject private var photoStore = MachinePhotoStore.shared
    let exercise: Exercise
    @State private var detailTab = 0 // 0 = Kurulum, 1 = Teknik, 2 = Hatalar
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showFormCamera = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ExerciseStageView(exercise: exercise, height: 340)

                // Clean single metadata line
                VStack(alignment: .leading, spacing: 4) {
                    let primaryLabels = exercise.primaryMuscles.compactMap { MuscleCatalog.labelsTR[$0] }.joined(separator: ", ")
                    Text("\(exercise.difficulty)  ·  Tempo \(exercise.tempo)  ·  \(exercise.defaultSets)×\(exercise.defaultRepRange)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(DemirTheme.secondaryText)
                    if !primaryLabels.isEmpty {
                        Text(primaryLabels)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(DemirTheme.accent)
                    }
                }
                .padding(.horizontal, 2)

                Picker("Bölüm", selection: $detailTab) {
                    Text("Kurulum").tag(0)
                    Text("Teknik").tag(1)
                    Text("Hatalar").tag(2)
                }
                .pickerStyle(.segmented)

                if detailTab == 0 {
                    DemirCard {
                        HStack {
                            Text("Gerçek Makine & Not")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(DemirTheme.secondaryText)
                            Spacer()
                            if photoStore.hasPhoto(for: exercise.id) {
                                Button(role: .destructive) {
                                    photoStore.deletePhoto(for: exercise.id)
                                    DemirTheme.hapticLight()
                                } label: {
                                    Text("Fotoğrafı Sil")
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(DemirTheme.danger)
                                }
                            }
                        }

                        if let uiImage = photoStore.loadImage(for: exercise.id) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFill()
                                .frame(maxWidth: .infinity)
                                .frame(height: 180)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Label(
                                photoStore.hasPhoto(for: exercise.id) ? "Fotoğrafı Değiştir" : "Gerçek Makine Fotoğrafı Ekle",
                                systemImage: "camera"
                            )
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(DemirTheme.surfaceElevated)
                            .foregroundStyle(DemirTheme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .onChange(of: selectedPhotoItem) { _, newItem in
                            guard let newItem else { return }
                            Task {
                                if let data = try? await newItem.loadTransferable(type: Data.self) {
                                    photoStore.saveImageData(data, for: exercise.id)
                                    DemirTheme.hapticSuccess()
                                }
                            }
                        }

                        TextField(
                            "Örn. Koltuk 4, pim 55 kg",
                            text: Binding(
                                get: { store.exerciseNotes[exercise.id] ?? "" },
                                set: { store.saveExerciseNote($0, for: exercise.id) }
                            )
                        )
                        .font(.subheadline)
                        .padding(10)
                        .background(DemirTheme.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }

                    DemirCard {
                        setupRow("Koltuk / Yükseklik", exercise.machineSetup.seatHeight)
                        Divider().overlay(DemirTheme.hairline)
                        setupRow("Pim / Ağırlık", exercise.machineSetup.pinAndWeight)
                        Divider().overlay(DemirTheme.hairline)
                        setupRow("Tutuş & Duruş", exercise.machineSetup.gripAndStance)
                        Divider().overlay(DemirTheme.hairline)
                        setupRow("Vücut Pozisyonu", exercise.machineSetup.bodyPosition)
                        Divider().overlay(DemirTheme.hairline)
                        setupRow("Güvenlik", exercise.machineSetup.safetyCheck)
                    }
                } else if detailTab == 1 {
                    Button {
                        DemirTheme.hapticMedium()
                        showFormCamera = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "camera.viewfinder")
                                .font(.body.weight(.bold))
                            Text("Kamera ile Formunu Analiz Et")
                                .font(.subheadline.weight(.bold))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                        }
                        .padding(14)
                        .background(DemirTheme.accent)
                        .foregroundStyle(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(DemirPressScaleStyle())

                    DemirCard {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(exercise.executionSteps.enumerated()), id: \.offset) { idx, step in
                                HStack(alignment: .top, spacing: 12) {
                                    Text("\(idx + 1)")
                                        .font(.caption.bold().monospacedDigit())
                                        .foregroundStyle(.black)
                                        .frame(width: 22, height: 22)
                                        .background(DemirTheme.accent)
                                        .clipShape(Circle())
                                    Text(step)
                                        .font(.subheadline)
                                        .foregroundStyle(DemirTheme.neutralText)
                                }
                            }
                        }
                        Divider().overlay(DemirTheme.hairline)
                        HStack(spacing: 8) {
                            Image(systemName: "wind").foregroundStyle(DemirTheme.secondaryText)
                            Text(exercise.breathing)
                                .font(.footnote)
                                .foregroundStyle(DemirTheme.secondaryText)
                        }
                    }
                } else {
                    DemirCard {
                        ForEach(Array(exercise.commonMistakes.enumerated()), id: \.offset) { idx, m in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(m.mistake)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(DemirTheme.danger)
                                Text(m.fix)
                                    .font(.footnote)
                                    .foregroundStyle(DemirTheme.neutralText)
                            }
                            if idx < exercise.commonMistakes.count - 1 {
                                Divider().overlay(DemirTheme.hairline)
                            }
                        }
                    }

                    let alts = EquipmentMatcherEngine.findAlternatives(for: exercise, profile: store.gymProfile)
                    if !alts.isEmpty {
                        DemirCard {
                            Text("Alternatifler")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(DemirTheme.secondaryText)
                            ForEach(alts) { alt in
                                NavigationLink {
                                    ExerciseDetailView(exercise: alt.exercise)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(alt.exercise.name)
                                                .font(.subheadline.weight(.medium))
                                                .foregroundStyle(DemirTheme.neutralText)
                                            Text(alt.reasonTR)
                                                .font(.caption)
                                                .foregroundStyle(DemirTheme.secondaryText)
                                        }
                                        Spacer()
                                        Circle()
                                            .fill(alt.isAvailable ? DemirTheme.accent : DemirTheme.warning)
                                            .frame(width: 7, height: 7)
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(DemirTheme.bgCanvas.ignoresSafeArea())
        .navigationTitle(exercise.name)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showFormCamera) {
            CameraFormAnalyzerView(
                initialMode: FormAnalysisMode.recommended(for: exercise),
                exerciseName: exercise.name
            )
        }
    }

    private func setupRow(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundStyle(DemirTheme.secondaryText)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(DemirTheme.neutralText)
        }
    }
}
