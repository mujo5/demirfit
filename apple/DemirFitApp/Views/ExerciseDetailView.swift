import DemirFitCore
import SwiftUI

struct ExerciseDetailView: View {
    @EnvironmentObject private var store: AppStore
    let exercise: Exercise

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Interactive SceneKit 3D Form Model
                Exercise3DModelCard(exercise: exercise, height: 300)

                // Badges
                HStack {
                    Text(exercise.difficulty)
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.green.opacity(0.18))
                        .clipShape(Capsule())
                    Text("Tempo: \(exercise.tempo)")
                        .font(.caption)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.secondary.opacity(0.2))
                        .clipShape(Capsule())
                    Text("\(exercise.defaultSets)×\(exercise.defaultRepRange)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                // Persistent Personal Machine Setup Note
                GroupBox {
                    TextField(
                        "Örn. Koltuk 4, pim 55 kg...",
                        text: Binding(
                            get: { store.exerciseNotes[exercise.id] ?? "" },
                            set: { store.saveExerciseNote($0, for: exercise.id) }
                        )
                    )
                    .font(.subheadline)
                } label: {
                    Label("Senin Kayıtlı Makine Ayarın", systemImage: "bookmark.fill")
                        .foregroundStyle(.cyan)
                }

                // Machine Setup Card
                GroupBox {
                    VStack(alignment: .leading, spacing: 8) {
                        setupRow("Koltuk / Yükseklik", exercise.machineSetup.seatHeight)
                        setupRow("Pim / Ağırlık", exercise.machineSetup.pinAndWeight)
                        setupRow("Tutuş & Duruş", exercise.machineSetup.gripAndStance)
                        setupRow("Vücut Pozisyonu", exercise.machineSetup.bodyPosition)
                        setupRow("Güvenlik", exercise.machineSetup.safetyCheck)
                    }
                } label: {
                    Label("Alet Kurulum & Ayar Kontrol Listesi", systemImage: "gearshape.2.fill")
                        .foregroundStyle(Color(red: 0.20, green: 0.83, blue: 0.60))
                }

                // Execution Steps
                GroupBox {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(exercise.executionSteps.enumerated()), id: \.offset) { idx, step in
                            HStack(alignment: .top, spacing: 8) {
                                Text("\(idx + 1)")
                                    .font(.caption.bold())
                                    .frame(width: 20, height: 20)
                                    .background(Color.green.opacity(0.2))
                                    .clipShape(Circle())
                                Text(step)
                                    .font(.subheadline)
                            }
                        }
                        Divider()
                        Label(exercise.breathing, systemImage: "wind")
                            .font(.caption)
                            .foregroundStyle(.cyan)
                    }
                } label: {
                    Label("Adım Adım Doğru Yapılış", systemImage: "checkmark.circle.fill")
                }

                // Common Mistakes
                GroupBox {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(exercise.commonMistakes, id: \.mistake) { m in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("✕ \(m.mistake)")
                                    .font(.caption.bold())
                                    .foregroundStyle(.pink)
                                Text("✓ \(m.fix)")
                                    .font(.caption)
                                    .foregroundStyle(.green)
                            }
                        }
                    }
                } label: {
                    Label("Sık Yapılan Hatalar", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }

                // Alternatives
                let alts = EquipmentMatcherEngine.findAlternatives(for: exercise, profile: store.gymProfile)
                if !alts.isEmpty {
                    GroupBox {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(alts) { alt in
                                NavigationLink {
                                    ExerciseDetailView(exercise: alt.exercise)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading) {
                                            Text(alt.exercise.name)
                                                .font(.caption.bold())
                                                .foregroundStyle(.primary)
                                            Text(alt.reasonTR)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Text(alt.isAvailable ? "Mevcut" : "Eksik")
                                            .font(.caption2.bold())
                                            .foregroundStyle(alt.isAvailable ? .green : .orange)
                                    }
                                }
                            }
                        }
                    } label: {
                        Label("Bu Alet Doluysa Alternatifler", systemImage: "arrow.left.arrow.right")
                    }
                }
            }
            .padding()
        }
        .navigationTitle(exercise.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func setupRow(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2.bold())
                .foregroundStyle(.secondary)
            Text(text)
                .font(.caption)
        }
    }
}
