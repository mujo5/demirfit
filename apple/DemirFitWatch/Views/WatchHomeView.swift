import DemirFitCore
import SwiftUI

struct WatchHomeView: View {
    @EnvironmentObject private var workoutManager: WatchWorkoutManager
    @EnvironmentObject private var standaloneStore: WatchStandaloneStore
    @State private var workoutKitNotice: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "dumbbell.fill")
                        .foregroundStyle(Color(red: 0.20, green: 0.83, blue: 0.60))
                    Text("DemirFit")
                        .font(.headline)
                }

                Text(standaloneStore.activeGym.name)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if standaloneStore.isClosedToday {
                    Label("Pazartesi Kapalı", systemImage: "calendar.badge.exclamationmark")
                        .font(.caption2.bold())
                        .foregroundStyle(.pink)
                }

                // Standalone Berlika Strength Day launcher
                if let firstDay = standaloneStore.activeProgram.days.first {
                    Button {
                        standaloneStore.startDay(firstDay)
                        workoutManager.startSession(mode: .strength)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Berlika Kuvvet")
                                .font(.caption.bold())
                            Text(firstDay.name)
                                .font(.system(size: 10))
                                .foregroundStyle(.black.opacity(0.8))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.20, green: 0.83, blue: 0.60))
                    .foregroundStyle(.black)
                }

                // Berlika 25m Pool Swim (Auto Water Lock)
                Button {
                    workoutManager.startSession(mode: .berlikaSwim25m)
                } label: {
                    Label("Havuz 25m (Kilitli)", systemImage: "figure.pool.swim")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.cyan)
                .foregroundStyle(.black)

                // Berlika Sauna / Hamam 12 dk Recovery Guard
                Button {
                    workoutManager.startSession(mode: .saunaRecovery)
                } label: {
                    Label("Sauna / Hamam (12d)", systemImage: "flame.fill")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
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
