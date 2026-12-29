import DemirFitCore
import SwiftUI

struct WatchHomeView: View {
    @EnvironmentObject private var workoutManager: WatchWorkoutManager
    @EnvironmentObject private var standaloneStore: WatchStandaloneStore
    @EnvironmentObject private var voiceCoach: WatchVoiceCoach
    @State private var workoutKitNotice: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "dumbbell.fill")
                        .foregroundStyle(Color(red: 0.20, green: 0.83, blue: 0.60))
                    Text("DemirFit SE")
                        .font(.headline)
                }

                Text(standaloneStore.activeGym.name)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                let perfCount = standaloneStore.lastPerformanceByExercise.count
                if perfCount > 0 {
                    Text("Kayıtlı ağırlık: \(perfCount) hareket")
                        .font(.system(size: 9))
                        .foregroundStyle(.cyan)
                }

                if let readiness = standaloneStore.morningReadiness {
                    Text("Hazırlık: \(readiness.score)/100 · \(readiness.tierTR)")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(readiness.score >= 78 ? .green : (readiness.score >= 55 ? .yellow : .pink))
                }

                if standaloneStore.isClosedToday {
                    Label("Pazartesi Kapalı", systemImage: "calendar.badge.exclamationmark")
                        .font(.caption2.bold())
                        .foregroundStyle(.pink)
                }

                Toggle(isOn: $voiceCoach.isEnabled) {
                    Label("Sesli Koç", systemImage: voiceCoach.isEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.caption2)
                }
                .tint(Color(red: 0.20, green: 0.83, blue: 0.60))

                // All Berlika Program Days selectable directly on Watch SE
                ForEach(standaloneStore.activeProgram.days) { day in
                    Button {
                        standaloneStore.startDay(day)
                        workoutManager.startSession(mode: .strength)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(day.name)
                                .font(.caption.bold())
                                .lineLimit(1)
                            Text(day.focus)
                                .font(.system(size: 9))
                                .foregroundStyle(.black.opacity(0.75))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.20, green: 0.83, blue: 0.60))
                    .foregroundStyle(.black)
                }

                // Berlika Zone 2 Cardio Lock
                Button {
                    workoutManager.startSession(mode: .cardioZone2)
                } label: {
                    Label("Bölge 2 Kardiyo Kilidi", systemImage: "heart.circle.fill")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                .foregroundStyle(.white)

                // Universal Pool / Open Water Swim (Auto Water Lock + DPS/SWOLF + Style)
                HStack(spacing: 4) {
                    Button {
                        workoutManager.startSession(mode: .berlikaSwim25m)
                    } label: {
                        Label("Yüzme · \(workoutManager.selectedPoolLength.shortLabel)", systemImage: "figure.pool.swim")
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.cyan)
                    .foregroundStyle(.black)

                    Button {
                        let all = SwimPoolLength.allCases
                        if let idx = all.firstIndex(of: workoutManager.selectedPoolLength) {
                            workoutManager.selectedPoolLength = all[(idx + 1) % all.count]
                        }
                    } label: {
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .buttonStyle(.bordered)
                    .frame(width: 34)
                }

                // WorkoutKit Swimming Plan Export
                Button {
                    Task {
                        let plan = SwimEngine.generatePlan(
                            goal: .fatLossZone2,
                            level: .intermediate,
                            poolLength: workoutManager.selectedPoolLength,
                            durationMinutes: 30
                        )
                        do {
                            try await WorkoutKitExporter.scheduleSwimPlan(plan)
                            workoutKitNotice = "Yüzme seti Apple Antrenman'a eklendi ✓"
                        } catch {
                            workoutKitNotice = "Yüzme planı aktarılamadı"
                        }
                    }
                } label: {
                    Label("WorkoutKit Yüzme", systemImage: "figure.pool.swim.circle")
                        .font(.caption2)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                // Berlika Sauna / Hamam SE safety note
                Button {
                    workoutManager.startSession(mode: .saunaRecovery)
                } label: {
                    Label("Sauna / Su (12d)", systemImage: "flame.fill")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                .foregroundStyle(.black)

                // Göz kapalı 2 dk 4-4-6 soğuma nefesi
                Button {
                    workoutManager.startSession(mode: .cooldownBreathing)
                } label: {
                    Label("Soğuma Nefesi (2d)", systemImage: "wind")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.teal)
                .foregroundStyle(.black)

                // WorkoutKit export to native Apple Workout app
                Button {
                    Task {
                        do {
                            try await WorkoutKitExporter.scheduleBerlikaCardioPlan()
                            workoutKitNotice = "Apple Antrenman'a eklendi ✓"
                        } catch {
                            workoutKitNotice = "Plan aktarılamadı"
                        }
                    }
                } label: {
                    Label("WorkoutKit Kardiyo", systemImage: "calendar.badge.plus")
                        .font(.caption2)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                if let workoutKitNotice {
                    Text(workoutKitNotice)
                        .font(.system(size: 9))
                        .foregroundStyle(.green)
                }
            }
            .padding(.horizontal, 6)
        }
    }
}
