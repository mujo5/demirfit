import DemirFitCore
import SwiftUI

struct ActiveWorkoutView: View {
    @EnvironmentObject private var store: AppStore
    @ObservedObject private var watch = WatchConnectivityManager.shared
    @State private var swapLogId: String?

    var body: some View {
        NavigationStack {
            if let workout = store.activeWorkout {
                ScrollView {
                    VStack(spacing: 14) {
                        // Top Watch + Rest banner
                        HStack {
                            if let restEnd = store.restEndDate, restEnd > Date() {
                                Label {
                                    Text(timerInterval: Date()...restEnd, countsDown: true)
                                        .font(.headline.monospacedDigit())
                                } icon: {
                                    Image(systemName: "timer")
                                }
                                .foregroundStyle(.orange)
                            } else {
                                Text(workout.name)
                                    .font(.headline)
                            }
                            Spacer()
                            if let hr = watch.liveHeartRateBpm {
                                Label("\(hr)", systemImage: "heart.fill")
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(.pink)
                            }
                            Button("Bitir") {
                                Task { await store.finishWorkout() }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color(red: 0.20, green: 0.83, blue: 0.60))
                            .foregroundStyle(.black)
                        }
                        .padding()
                        .background(Color(red: 0.07, green: 0.08, blue: 0.11))
                        .clipShape(RoundedRectangle(cornerRadius: 16))

                        ForEach(workout.exercises) { exLog in
                            if let ex = store.catalog.exerciseById[exLog.exerciseId] {
                                exerciseCard(exLog: exLog, exercise: ex)
                            }
                        }
                    }
                    .padding()
                }
                .navigationTitle("Aktif Antrenman")
                .navigationBarTitleDisplayMode(.inline)
            } else {
                List {
                    ForEach(store.catalog.programs) { program in
                        Section(program.name) {
                            ForEach(program.days) { day in
                                Button {
                                    store.startWorkout(program: program, day: day)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading) {
                                            Text(day.name)
                                                .font(.subheadline.bold())
                                                .foregroundStyle(.primary)
                                            Text(day.focus)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: "play.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(Color(red: 0.20, green: 0.83, blue: 0.60))
                                    }
                                }
                            }
                        }
                    }
                }
                .navigationTitle("Antrenman Başlat")
            }
        }
    }

    private func exerciseCard(exLog: ExerciseLog, exercise: Exercise) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                NavigationLink {
                    ExerciseDetailView(exercise: exercise)
                } label: {
                    VStack(alignment: .leading) {
                        Text(exercise.name)
                            .font(.subheadline.bold())
                            .foregroundStyle(.primary)
                        Text("Hedef: \(exLog.targetReps) · Dinlenme \(exLog.restSeconds) sn")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Menu("Alet Dolu?") {
                    ForEach(EquipmentMatcherEngine.findAlternatives(for: exercise, profile: store.gymProfile)) { alt in
                        Button("\(alt.exercise.name) (\(alt.isAvailable ? "Mevcut" : "Eksik"))") {
                            store.swapExercise(exerciseLogId: exLog.id, newExerciseId: alt.exercise.id)
                        }
                    }
                }
                .font(.caption.bold())
                .foregroundStyle(.orange)
            }

            if let suggestion = ProgressiveOverloadEngine.suggestNextTarget(for: exercise, history: store.sessions) {
                Text("Öneri: \(String(format: "%.1f", suggestion.suggestedWeightKg)) kg × \(suggestion.suggestedReps) — \(suggestion.reasonTR)")
                    .font(.caption2)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.green.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            ForEach(Array(exLog.sets.enumerated()), id: \.element.id) { idx, st in
                HStack {
                    Text(st.type == .normal ? "\(idx + 1)" : st.type.rawValue)
                        .font(.caption.bold())
                        .frame(width: 28, height: 28)
                        .background(Color.secondary.opacity(0.2))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    Text("\(String(format: "%.1f", st.weight)) kg")
                        .font(.subheadline.monospacedDigit())
                    Spacer()
                    Text("\(st.reps) tekrar")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        store.toggleSetCompleted(exerciseLogId: exLog.id, setId: st.id)
                    } label: {
                        Image(systemName: st.completed ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(st.completed ? .green : .secondary)
                    }
                }
            }
        }
        .padding()
        .background(Color(red: 0.07, green: 0.08, blue: 0.11))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}
