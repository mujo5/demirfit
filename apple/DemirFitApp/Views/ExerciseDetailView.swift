import DemirFitCore
import SwiftUI

struct ExerciseDetailView: View {
    @EnvironmentObject private var store: AppStore
    let exercise: Exercise

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Hero Interactive Sculpted 3D SceneKit Studio
                Exercise3DModelCard(exercise: exercise, height: 350)

                // Quick Stats Strip
                HStack(spacing: 8) {
                    DemirChip(label: exercise.difficulty, isSelected: true, color: DemirTheme.emerald)
                    DemirChip(label: "Tempo \(exercise.tempo)", isSelected: false)
                    DemirChip(label: "\(exercise.defaultSets)×\(exercise.defaultRepRange)", isSelected: true, color: DemirTheme.cyan)
                    Spacer()
                }

                // Persistent Personal Machine Setup Note
                DemirCard(accentGlow: DemirTheme.cyan) {
                    DemirSectionHeader(eyebrow: "Kişisel Ayar", title: "Kayıtlı Makine Notun")
                    TextField(
                        "Örn. Koltuk 4, pim 55 kg...",
                        text: Binding(
                            get: { store.exerciseNotes[exercise.id] ?? "" },
                            set: { store.saveExerciseNote($0, for: exercise.id) }
                        )
                    )
                    .font(.subheadline)
                    .padding(10)
                    .background(DemirTheme.cardElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                // Machine Setup Card
                DemirCard {
                    DemirSectionHeader(eyebrow: "Kurulum", title: "Alet Ayar Kontrol Listesi")
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        setupTile("Koltuk / Yükseklik", exercise.machineSetup.seatHeight)
                        setupTile("Pim / Ağırlık", exercise.machineSetup.pinAndWeight)
                        setupTile("Tutuş & Duruş", exercise.machineSetup.gripAndStance)
                        setupTile("Vücut Pozisyonu", exercise.machineSetup.bodyPosition)
                    }
                    setupTile("Güvenlik Kontrolü", exercise.machineSetup.safetyCheck)
                }

                // Execution Steps
                DemirCard {
                    DemirSectionHeader(eyebrow: "Teknik", title: "Adım Adım Doğru Yapılış")
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(exercise.executionSteps.enumerated()), id: \.offset) { idx, step in
                            HStack(alignment: .top, spacing: 10) {
                                Text("\(idx + 1)")
                                    .font(.caption.bold().monospacedDigit())
                                    .foregroundStyle(.black)
                                    .frame(width: 22, height: 22)
                                    .background(DemirTheme.emerald)
                                    .clipShape(Circle())
                                Text(step)
                                    .font(.subheadline)
                                    .foregroundStyle(.white.opacity(0.92))
                            }
                        }
                    }
                    Divider().overlay(Color.white.opacity(0.08))
                    HStack(spacing: 8) {
                        Image(systemName: "wind").foregroundStyle(DemirTheme.cyan)
                        Text(exercise.breathing).font(.caption).foregroundStyle(DemirTheme.cyan)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(DemirTheme.cyan.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                // Common Mistakes
                DemirCard(accentGlow: DemirTheme.amber) {
                    DemirSectionHeader(eyebrow: "Dikkat", title: "Sık Yapılan Hatalar & Düzeltme")
                    VStack(spacing: 8) {
                        ForEach(exercise.commonMistakes, id: \.mistake) { m in
                            VStack(alignment: .leading, spacing: 4) {
                                Text("✕ \(m.mistake)")
                                    .font(.caption.bold())
                                    .foregroundStyle(DemirTheme.coral)
                                Text("✓ \(m.fix)")
                                    .font(.caption)
                                    .foregroundStyle(DemirTheme.emerald)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(DemirTheme.cardElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 11))
                        }
                    }
                }

                // Alternatives
                let alts = EquipmentMatcherEngine.findAlternatives(for: exercise, profile: store.gymProfile)
                if !alts.isEmpty {
                    DemirCard {
                        DemirSectionHeader(eyebrow: "Yedek Plan", title: "Bu Alet Doluysa Alternatifler")
                        ForEach(alts) { alt in
                            NavigationLink {
                                ExerciseDetailView(exercise: alt.exercise)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(alt.exercise.name)
                                            .font(.caption.bold())
                                            .foregroundStyle(.white)
                                        Text(alt.reasonTR)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(alt.isAvailable ? "Mevcut" : "Eksik")
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background((alt.isAvailable ? DemirTheme.emerald : DemirTheme.amber).opacity(0.16))
                                        .foregroundStyle(alt.isAvailable ? DemirTheme.emerald : DemirTheme.amber)
                                        .clipShape(Capsule())
                                }
                                .padding(10)
                                .background(DemirTheme.cardElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 11))
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .background(DemirTheme.bgCanvas.ignoresSafeArea())
        .navigationTitle(exercise.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func setupTile(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title.uppercased())
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(DemirTheme.emerald)
            Text(text)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.88))
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(DemirTheme.cardElevated)
        .clipShape(RoundedRectangle(cornerRadius: 11))
    }
}
