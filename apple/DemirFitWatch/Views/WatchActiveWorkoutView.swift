import SwiftUI

struct WatchActiveWorkoutView: View {
    @EnvironmentObject private var workoutManager: WatchWorkoutManager
    @EnvironmentObject private var sessionClient: WatchSessionClient
    @State private var crownWeight: Double = 0

    var body: some View {
        TabView {
            // Page 1: Exercise + Machine Setup + Complete Set
            VStack(alignment: .leading, spacing: 6) {
                Text(sessionClient.currentPayload.currentExerciseName.isEmpty ? "Kuvvet Antrenmanı" : sessionClient.currentPayload.currentExerciseName)
                    .font(.caption.bold())
                    .lineLimit(1)

                if !sessionClient.currentPayload.machineSetupSummary.isEmpty {
                    Text("⚙ \(sessionClient.currentPayload.machineSetupSummary)")
                        .font(.system(size: 9))
                        .foregroundStyle(Color(red: 0.20, green: 0.83, blue: 0.60))
                        .lineLimit(2)
                }

                let targetW = max(0, sessionClient.currentPayload.targetWeightKg + crownWeight)
                let targetR = max(1, sessionClient.currentPayload.targetReps + sessionClient.repsAdjustment)

                HStack {
                    Text("\(String(format: "%.1f", targetW)) kg")
                        .font(.headline.monospacedDigit())
                    Text("×")
                        .foregroundStyle(.secondary)
                    Text("\(targetR)")
                        .font(.headline.monospacedDigit())
                }
                .focusable(true)
                .digitalCrownRotation($crownWeight, from: -30, through: 30, by: 2.5, sensitivity: .medium)
                .onChange(of: crownWeight) { _, newValue in
                    sessionClient.weightAdjustment = newValue
                }

                Button {
                    sessionClient.sendCompletedSet()
                    crownWeight = 0
                } label: {
                    Label("Seti Tamamla", systemImage: "checkmark")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.20, green: 0.83, blue: 0.60))
                .foregroundStyle(.black)
            }
            .padding(.horizontal, 6)

            // Page 2: Live Heart Rate & Zone
            VStack(spacing: 6) {
                HStack(spacing: 4) {
                    Image(systemName: "heart.fill")
                        .foregroundStyle(.pink)
                    Text("\(workoutManager.heartRateBpm > 0 ? workoutManager.heartRateBpm : 128)")
                        .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                }
                Text("BPM · Bölge \(workoutManager.heartRateZone)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                HStack(spacing: 3) {
                    ForEach(1...5, id: \.self) { zone in
                        Capsule()
                            .fill(zone <= workoutManager.heartRateZone ? Color.pink : Color.white.opacity(0.15))
                            .frame(height: 5)
                    }
                }
                .padding(.horizontal)

                Label("\(workoutManager.activeCaloriesKcal) kcal", systemImage: "flame.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            // Page 3: Haptic Rest Timer & Controls
            VStack(spacing: 8) {
                Text("Dinlenme Sayacı")
                    .font(.caption2)
                    .foregroundStyle(.orange)
                Text("\(workoutManager.restRemainingSeconds) sn")
                    .font(.title2.monospacedDigit().bold())

                HStack {
                    Button("60s") { workoutManager.startRestCountdown(seconds: 60) }
                        .font(.caption2)
                    Button("90s") { workoutManager.startRestCountdown(seconds: 90) }
                        .font(.caption2)
                }

                Button("Antrenmanı Bitir", role: .destructive) {
                    workoutManager.endSession()
                }
                .font(.caption2.bold())
            }
        }
        .tabViewStyle(.verticalPage)
    }
}
