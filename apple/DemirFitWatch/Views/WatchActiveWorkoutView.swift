import DemirFitCore
import SwiftUI

struct WatchActiveWorkoutView: View {
    @Environment(\.isLuminanceReduced) private var isAOD
    @EnvironmentObject private var workoutManager: WatchWorkoutManager
    @EnvironmentObject private var sessionClient: WatchSessionClient
    @EnvironmentObject private var standaloneStore: WatchStandaloneStore
    @EnvironmentObject private var motionDetector: MotionRepDetector
    @State private var crownWeight: Double = 0
    @State private var showAlternatives = false

    private var activeExerciseName: String {
        if let ex = standaloneStore.currentExerciseMeta {
            return ex.name
        }
        return sessionClient.currentPayload.currentExerciseName.isEmpty
            ? workoutManager.mode.labelTR
            : sessionClient.currentPayload.currentExerciseName
    }

    private var activeSetupSummary: String {
        if let eq = standaloneStore.currentEquipmentMeta {
            return eq.setupSummary
        }
        return sessionClient.currentPayload.machineSetupSummary
    }

    private var baseWeight: Double {
        standaloneStore.currentSetLog?.weight ?? sessionClient.currentPayload.targetWeightKg
    }

    private var baseReps: Int {
        standaloneStore.currentSetLog?.reps ?? sessionClient.currentPayload.targetReps
    }

    private func completeSetAction() {
        let finalW = max(0, baseWeight + crownWeight)
        let finalR = max(1, motionDetector.snapshot.repCount > 0 ? motionDetector.snapshot.repCount : baseReps)
        if standaloneStore.activeWorkout != nil {
            standaloneStore.completeCurrentSet(weightKg: finalW, reps: finalR)
            let restSec = standaloneStore.currentExerciseLog?.restSeconds ?? 90
            workoutManager.startRestCountdown(seconds: restSec)
        } else {
            sessionClient.sendCompletedSet()
        }
        motionDetector.reset()
        crownWeight = 0
    }

    var body: some View {
        if isAOD {
            // Ultra low-power Always-On Display view
            VStack(spacing: 6) {
                Text(activeExerciseName)
                    .font(.caption.bold())
                    .lineLimit(1)
                    .foregroundStyle(.white.opacity(0.7))
                if workoutManager.restRemainingSeconds > 0 {
                    Text("\(workoutManager.restRemainingSeconds)s")
                        .font(.system(size: 38, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.orange.opacity(0.85))
                } else {
                    Text("\(workoutManager.heartRateBpm > 0 ? workoutManager.heartRateBpm : 132) BPM")
                        .font(.title2.monospacedDigit())
                        .foregroundStyle(.pink.opacity(0.8))
                }
                Text(workoutManager.mode.labelTR)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        } else {
            TabView {
                // Page 1: Exercise + Machine Setup + CoreMotion Reps + Double Tap Complete
                pageOneControl

                // Page 2: Karvonen Heart Rate + HRR + TRIMP Strain
                pageTwoBiometrics

                // Page 3: Smart Rest Timer / Pool Water Lock / Sauna Safety
                pageThreeRecoveryAndEnd

                // Page 4: Detailed Setup Checklist for Current Machine
                pageFourSetupGuide
            }
            .tabViewStyle(.verticalPage)
            .sheet(isPresented: $showAlternatives) {
                List(standaloneStore.currentAlternatives) { alt in
                    Button {
                        standaloneStore.swapCurrentExercise(to: alt.exercise.id)
                        showAlternatives = false
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(alt.exercise.name)
                                .font(.caption.bold())
                            Text(alt.reasonTR)
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private var pageOneControl: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(activeExerciseName)
                    .font(.caption.bold())
                    .lineLimit(1)
                Spacer()
                if workoutManager.mode == .strength {
                    Button {
                        showAlternatives = true
                    } label: {
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.caption2)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.orange)
                }
            }

            if !activeSetupSummary.isEmpty && workoutManager.mode == .strength {
                Text("⚙ \(activeSetupSummary)")
                    .font(.system(size: 9))
                    .foregroundStyle(Color(red: 0.20, green: 0.83, blue: 0.60))
                    .lineLimit(2)
            }

            if workoutManager.mode == .saunaRecovery {
                let mins = workoutManager.elapsedSeconds / 60
                let secs = workoutManager.elapsedSeconds % 60
                Text(String(format: "%02d:%02d / 12:00", mins, secs))
                    .font(.title3.monospacedDigit().bold())
                    .foregroundStyle(.orange)
                if let safety = workoutManager.saunaSafety {
                    Text(safety.messageTR)
                        .font(.system(size: 9))
                        .foregroundStyle(safety.isCritical ? .red : .orange)
                }
            } else if workoutManager.mode == .berlikaSwim25m {
                Label("25m Havuz · Su Kilidi \(workoutManager.waterLockEnabled ? "Aktif" : "Kapalı")", systemImage: "drop.fill")
                    .font(.caption2)
                    .foregroundStyle(.cyan)
                Text("\(workoutManager.elapsedSeconds / 60) dk")
                    .font(.title2.monospacedDigit().bold())
            } else {
                HStack {
                    Text("\(String(format: "%.1f", max(0, baseWeight + crownWeight))) kg")
                        .font(.headline.monospacedDigit())
                    Text("×")
                        .foregroundStyle(.secondary)
                    Text("\(max(1, baseReps))")
                        .font(.headline.monospacedDigit())
                }
                .focusable(true)
                .digitalCrownRotation($crownWeight, from: -30, through: 30, by: 2.5, sensitivity: .medium)
                .onChange(of: crownWeight) { _, newValue in
                    sessionClient.weightAdjustment = newValue
                }

                // Live CoreMotion rep & tempo badge
                if motionDetector.snapshot.repCount > 0 {
                    Text("AI Tekrar: \(motionDetector.snapshot.repCount) · \(String(format: "%.1f", motionDetector.snapshot.avgEccentricSec))↓/\(String(format: "%.1f", motionDetector.snapshot.avgConcentricSec))↑s")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.cyan)
                }
                if let fatigue = motionDetector.snapshot.fatigueHintTR {
                    Text(fatigue)
                        .font(.system(size: 9))
                        .foregroundStyle(.orange)
                }

                completeButton
            }
        }
        .padding(.horizontal, 6)
    }

    @ViewBuilder
    private var completeButton: some View {
        if #available(watchOS 11.0, *) {
            Button(action: completeSetAction) {
                Label("Seti Tamamla", systemImage: "checkmark")
                    .font(.caption.bold())
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.20, green: 0.83, blue: 0.60))
            .foregroundStyle(.black)
            .handGestureShortcut(.primaryAction)
        } else {
            Button(action: completeSetAction) {
                Label("Seti Tamamla", systemImage: "checkmark")
                    .font(.caption.bold())
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.20, green: 0.83, blue: 0.60))
            .foregroundStyle(.black)
        }
    }

    private var pageTwoBiometrics: some View {
        VStack(spacing: 5) {
            HStack(spacing: 4) {
                Image(systemName: "heart.fill")
                    .foregroundStyle(.pink)
                Text("\(workoutManager.heartRateBpm > 0 ? workoutManager.heartRateBpm : 132)")
                    .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
            }
            Text("Karvonen Bölge \(workoutManager.heartRateZone)")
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

            HStack(spacing: 10) {
                Label("\(workoutManager.activeCaloriesKcal)", systemImage: "flame.fill")
                    .foregroundStyle(.orange)
                Label("Yük \(workoutManager.strainScore)", systemImage: "bolt.fill")
                    .foregroundStyle(.green)
            }
            .font(.caption2.monospacedDigit())

            if let readiness = workoutManager.restReadiness {
                Text(readiness.messageTR)
                    .font(.system(size: 9))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(readiness.isReady ? .green : .orange)
            }
        }
    }

    private var pageThreeRecoveryAndEnd: some View {
        VStack(spacing: 6) {
            Text("Akıllı Dinlenme")
                .font(.caption2)
                .foregroundStyle(.orange)
            Text("\(workoutManager.restRemainingSeconds) sn")
                .font(.title2.monospacedDigit().bold())

            HStack(spacing: 4) {
                Button("-15s") { workoutManager.adjustRest(deltaSeconds: -15) }
                    .font(.caption2)
                Button("+15s") { workoutManager.adjustRest(deltaSeconds: 15) }
                    .font(.caption2)
                Button("90s") { workoutManager.startRestCountdown(seconds: 90) }
                    .font(.caption2)
            }

            if workoutManager.mode == .berlikaSwim25m {
                Button("Su Kilidi") { workoutManager.enableWaterLock() }
                    .font(.caption2)
                    .tint(.cyan)
            }

            Button("Antrenmanı Bitir", role: .destructive) {
                workoutManager.endSession()
            }
            .font(.caption2.bold())
        }
    }

    private var pageFourSetupGuide: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text("Alet Kurulum")
                    .font(.caption.bold())
                    .foregroundStyle(Color(red: 0.20, green: 0.83, blue: 0.60))
                if let setup = standaloneStore.currentExerciseMeta?.machineSetup {
                    Text("Koltuk: \(setup.seatHeight)")
                        .font(.system(size: 10))
                    Text("Pim: \(setup.pinAndWeight)")
                        .font(.system(size: 10))
                    Text("Tutuş: \(setup.gripAndStance)")
                        .font(.system(size: 10))
                    Text("Güvenlik: \(setup.safetyCheck)")
                        .font(.system(size: 10))
                        .foregroundStyle(.orange)
                } else {
                    Text(activeSetupSummary.isEmpty ? "Bu mod için kurulum notu yok." : activeSetupSummary)
                        .font(.system(size: 10))
                }
            }
            .padding(.horizontal, 6)
        }
    }
}
