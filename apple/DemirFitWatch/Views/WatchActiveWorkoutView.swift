import DemirFitCore
import SwiftUI

enum SECrownMode: String, CaseIterable {
    case weight = "Kg"
    case reps = "Tekrar"
    case rpe = "RPE"
}

struct WatchActiveWorkoutView: View {
    @Environment(\.isLuminanceReduced) private var isAOD
    @EnvironmentObject private var workoutManager: WatchWorkoutManager
    @EnvironmentObject private var sessionClient: WatchSessionClient
    @EnvironmentObject private var standaloneStore: WatchStandaloneStore
    @EnvironmentObject private var motionDetector: MotionRepDetector
    @EnvironmentObject private var voiceCoach: WatchVoiceCoach

    @State private var crownMode: SECrownMode = .weight
    @State private var crownValue: Double = 0
    @State private var weightDelta: Double = 0
    @State private var repsDelta: Int = 0
    @State private var rpeValue: Double = 8.0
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
        let finalW = max(0, baseWeight + weightDelta)
        let detected = motionDetector.snapshot.repCount
        let finalR = max(1, detected > 0 ? detected : (baseReps + repsDelta))
        if standaloneStore.activeWorkout != nil {
            standaloneStore.completeCurrentSet(weightKg: finalW, reps: finalR, rpe: rpeValue)
            let restSec = standaloneStore.currentExerciseLog?.restSeconds ?? 90
            workoutManager.startRestCountdown(seconds: restSec)
        } else {
            sessionClient.weightAdjustment = weightDelta
            sessionClient.repsAdjustment = repsDelta
            sessionClient.sendCompletedSet()
        }
        motionDetector.reset()
        weightDelta = 0
        repsDelta = 0
        crownValue = 0
    }

    var body: some View {
        if isAOD {
            // For Series/Ultra devices with AOD (Watch SE turns screen off cleanly)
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
            }
        } else {
            TabView {
                pageOneControl
                pageTwoBiometrics
                pageThreeRecoveryAndEnd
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
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(activeExerciseName)
                    .font(.caption.bold())
                    .lineLimit(1)
                if standaloneStore.isDeloadActive && workoutManager.mode == .strength {
                    Text("Deload %85")
                        .font(.system(size: 7, weight: .bold))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.25))
                        .foregroundStyle(.orange)
                        .clipShape(Capsule())
                }
                Spacer()
                Button {
                    voiceCoach.isEnabled.toggle()
                } label: {
                    Image(systemName: voiceCoach.isEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.caption2)
                        .foregroundStyle(voiceCoach.isEnabled ? .cyan : .secondary)
                }
                .buttonStyle(.plain)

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

            if workoutManager.mode == .cooldownBreathing {
                let phase = workoutManager.breathingPhase ?? HealthSafetyEngine.breathingPhase(elapsedSeconds: workoutManager.elapsedSeconds)
                Label("4-4-6 Soğuma Nefesi", systemImage: "wind")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.teal)
                Text("\(phase.remainingInPhase)s")
                    .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                Text(phase.labelTR)
                    .font(.caption.bold())
                    .foregroundStyle(.teal)
                Text("Döngü \(phase.cycleNumber) · Titreşimli rehber")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            } else if workoutManager.mode == .saunaRecovery {
                let mins = workoutManager.elapsedSeconds / 60
                let secs = workoutManager.elapsedSeconds % 60
                Text(String(format: "%02d:%02d / 12:00", mins, secs))
                    .font(.title3.monospacedDigit().bold())
                    .foregroundStyle(.orange)
                Text("SE Uyarı: 70–90°C ısıda conta zarar görebilir. Saunadan önce çıkar, çıkışta 500 ml su iç.")
                    .font(.system(size: 9))
                    .foregroundStyle(.yellow)
                    .lineLimit(3)
                if let safety = workoutManager.saunaSafety, safety.isCritical {
                    Text(safety.messageTR)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.red)
                }
            } else if workoutManager.mode == .cardioZone2 {
                Label("Bölge 2 Nabız Kilidi", systemImage: "heart.circle.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.blue)
                Text("\(workoutManager.heartRateBpm > 0 ? workoutManager.heartRateBpm : 128) BPM")
                    .font(.title2.monospacedDigit().bold())
                if let lock = workoutManager.zone2Lock {
                    Text("Hedef: \(lock.lowerBpm)–\(lock.upperBpm) BPM")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Text(lock.cueTR)
                        .font(.caption.bold())
                        .foregroundStyle(lock.inZone ? .green : .yellow)
                }
            } else if workoutManager.mode == .berlikaSwim25m {
                Label("\(workoutManager.selectedPoolLength.shortLabel) · \(workoutManager.swimStrokeStyleTR) · \(workoutManager.waterLockEnabled ? "Kilitli" : "Açık")", systemImage: "drop.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.cyan)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(workoutManager.swimLapCount)")
                        .font(.title2.monospacedDigit().bold())
                    Text("tur")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(workoutManager.swimDistanceMeters) m")
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(.cyan)
                }
                if let pace = workoutManager.swimPacePer100mSec {
                    Text("Tempo: \(SwimEngine.formatPace(pace))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                if let dps = workoutManager.swimDpsMeters, let spm = workoutManager.swimSpm {
                    Text(String(format: "DPS: %.2fm · %d kulaç/dk", dps, spm))
                        .font(.system(size: 9, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.green)
                }
                if let swolf = workoutManager.swimSwolfScore {
                    Text("SWOLF: \(swolf) · \(workoutManager.swimEfficiencyTR ?? "")")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.cyan)
                }
            } else {
                // SE 40/44mm 3-way Crown Switcher: Kg / Tekrar / RPE
                HStack(spacing: 3) {
                    ForEach(SECrownMode.allCases, id: \.self) { m in
                        Button {
                            crownMode = m
                            crownValue = m == .weight ? weightDelta : (m == .reps ? Double(repsDelta) : rpeValue)
                        } label: {
                            let labelText: String = {
                                switch m {
                                case .weight: return "\(String(format: "%.1f", max(0, baseWeight + weightDelta)))"
                                case .reps: return "\(max(1, baseReps + repsDelta))"
                                case .rpe: return "\(String(format: "%.1f", rpeValue))"
                                }
                            }()
                            VStack(spacing: 0) {
                                Text(labelText)
                                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                                Text(m.rawValue)
                                    .font(.system(size: 8))
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 3)
                            .background(crownMode == m ? Color.green.opacity(0.25) : Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .focusable(true)
                .digitalCrownRotation(
                    $crownValue,
                    from: crownMode == .rpe ? 6.0 : -30.0,
                    through: crownMode == .rpe ? 10.0 : 30.0,
                    by: crownMode == .weight ? 2.5 : (crownMode == .reps ? 1.0 : 0.5),
                    sensitivity: .medium
                )
                .onChange(of: crownValue) { _, newValue in
                    switch crownMode {
                    case .weight: weightDelta = newValue
                    case .reps: repsDelta = Int(newValue.rounded())
                    case .rpe: rpeValue = max(6.0, min(10.0, newValue))
                    }
                }

                // Battery-aware CoreMotion status & Tempo 3-1-1 toggle
                HStack(spacing: 4) {
                    Circle()
                        .fill(workoutManager.isMotionSleepingForBattery ? Color.orange : Color.cyan)
                        .frame(width: 6, height: 6)
                    if workoutManager.isMotionSleepingForBattery {
                        Text("Pil Koruma: Uyku")
                            .font(.system(size: 8))
                            .foregroundStyle(.orange)
                    } else if workoutManager.tempoMetronomeEnabled && !workoutManager.tempoPhaseLabelTR.isEmpty {
                        Text(workoutManager.tempoPhaseLabelTR)
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.green)
                    } else if motionDetector.snapshot.repCount > 0 {
                        Text("AI: \(motionDetector.snapshot.repCount)t · \(String(format: "%.1f", motionDetector.snapshot.avgEccentricSec))↓/\(String(format: "%.1f", motionDetector.snapshot.avgConcentricSec))↑s")
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundStyle(.cyan)
                    } else {
                        Text("50Hz Aktif")
                            .font(.system(size: 8))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        workoutManager.tempoMetronomeEnabled.toggle()
                    } label: {
                        Text(workoutManager.tempoMetronomeEnabled ? "3-1-1 ✓" : "3-1-1")
                            .font(.system(size: 7, weight: .bold))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(workoutManager.tempoMetronomeEnabled ? Color.green.opacity(0.25) : Color.white.opacity(0.1))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }

                completeButton
            }
        }
        .padding(.horizontal, 5)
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
                if let exId = standaloneStore.currentExerciseLog?.exerciseId,
                   let personalNote = standaloneStore.machineNotesByExercise[exId],
                   !personalNote.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Kayıtlı Makine Ayarın")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.cyan)
                        Text(personalNote)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .padding(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.cyan.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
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
