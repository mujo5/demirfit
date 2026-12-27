import DemirFitCore
import Foundation
import WatchConnectivity

/// Allows running a full Berlika Spor Tesisi workout directly on Apple Watch SE with iPhone left in the locker.
/// Remembers last working weights/reps/RPE locally in UserDefaults and merges synced history from iPhone.
@MainActor
public final class WatchStandaloneStore: ObservableObject {
    public static let shared = WatchStandaloneStore()
    public let catalog = CatalogRepository.shared

    private let lastPerfKey = "demirfit_watch_last_perf_v1"
    private let machineNotesKey = "demirfit_watch_machine_notes_v1"

    @Published public var activeGym: GymFacility
    @Published public var activeProgram: Program
    @Published public var activeWorkout: WorkoutSession?
    @Published public var currentExerciseIndex: Int = 0
    @Published public var currentSetIndex: Int = 0
    @Published public var lastPerformanceByExercise: [String: WatchLastPerformance] = [:]
    @Published public var machineNotesByExercise: [String: String] = [:]
    @Published public var mesocycleWeek: Int = 1
    @Published public var isDeloadActive: Bool = false
    @Published public var morningReadiness: SEReadinessReport?

    private init() {
        let berlika = catalog.gymById["berlika-meram"] ?? catalog.gyms[0]
        self.activeGym = berlika
        self.activeProgram = ProgramGeneratorEngine.generateProgram(
            for: berlika,
            daysPerWeek: 4,
            goal: .hypertrophy,
            includeCardio: true,
            catalog: catalog
        )
        loadLastPerformances()
        loadMachineNotes()
    }

    private func loadMachineNotes() {
        guard let data = UserDefaults.standard.data(forKey: machineNotesKey),
              let decoded = try? JSONDecoder().decode([String: String].self, from: data) else {
            return
        }
        machineNotesByExercise = decoded
    }

    private func saveMachineNotes() {
        if let data = try? JSONEncoder().encode(machineNotesByExercise) {
            UserDefaults.standard.set(data, forKey: machineNotesKey)
        }
    }

    public func setMachineNote(_ note: String, for exerciseId: String) {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            machineNotesByExercise.removeValue(forKey: exerciseId)
        } else {
            machineNotesByExercise[exerciseId] = trimmed
        }
        saveMachineNotes()
    }

    public func mergeSyncedMachineNotes(_ map: [String: String]) {
        for (exId, note) in map {
            let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                machineNotesByExercise[exId] = trimmed
            }
        }
        saveMachineNotes()
    }

    private func loadLastPerformances() {
        guard let data = UserDefaults.standard.data(forKey: lastPerfKey),
              let decoded = try? JSONDecoder().decode([String: WatchLastPerformance].self, from: data) else {
            return
        }
        lastPerformanceByExercise = decoded
    }

    private func saveLastPerformances() {
        if let data = try? JSONEncoder().encode(lastPerformanceByExercise) {
            UserDefaults.standard.set(data, forKey: lastPerfKey)
        }
    }

    public func mergeSyncedPerformances(_ map: [String: WatchLastPerformance]) {
        for (exId, incoming) in map {
            if let existing = lastPerformanceByExercise[exId] {
                if incoming.updatedAt >= existing.updatedAt {
                    lastPerformanceByExercise[exId] = incoming
                }
            } else {
                lastPerformanceByExercise[exId] = incoming
            }
        }
        saveLastPerformances()
    }

    public var isClosedToday: Bool {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "tr_TR")
        fmt.dateFormat = "EEEE"
        let todayName = fmt.string(from: Date()).capitalized
        return activeGym.closedDays.contains { $0.caseInsensitiveCompare(todayName) == .orderedSame }
    }

    public var currentExerciseLog: ExerciseLog? {
        guard let w = activeWorkout, w.exercises.indices.contains(currentExerciseIndex) else { return nil }
        return w.exercises[currentExerciseIndex]
    }

    public var currentExerciseMeta: Exercise? {
        currentExerciseLog.flatMap { catalog.exerciseById[$0.exerciseId] }
    }

    public var currentEquipmentMeta: EquipmentItem? {
        currentExerciseMeta.flatMap { catalog.equipmentById[$0.equipmentId] }
    }

    public var currentSetLog: WorkoutSetLog? {
        guard let exLog = currentExerciseLog, exLog.sets.indices.contains(currentSetIndex) else { return nil }
        return exLog.sets[currentSetIndex]
    }

    public var currentAlternatives: [AlternativeSuggestion] {
        guard let ex = currentExerciseMeta else { return [] }
        return EquipmentMatcherEngine.findAlternatives(
            for: ex,
            profile: activeGym.toGymProfile(),
            catalog: catalog,
            limit: 4
        )
    }

    private func suggestedStartTarget(for exerciseId: String) -> (weight: Double, reps: Int, rpe: Double) {
        if let last = lastPerformanceByExercise[exerciseId] {
            // Simple progressive overload nudge when last RPE <= 8.5
            let bump = (last.rpe ?? 8.5) <= 8.0 && last.weightKg > 0 ? 2.5 : 0.0
            return (last.weightKg + bump, last.reps, last.rpe ?? 8.0)
        }
        let ex = catalog.exerciseById[exerciseId]
        let defaultW = ex?.category == "bodyweight" ? 0.0 : 20.0
        return (defaultW, 10, 8.0)
    }

    public func startDay(_ day: ProgramDay) {
        let mesoState = MesocycleState(totalWeeks: 5, currentWeek: mesocycleWeek, isDeloadActive: isDeloadActive)
        let prescription = MesocycleEngine.prescription(for: mesoState)
        let applyingDeload = isDeloadActive || mesocycleWeek >= mesoState.totalWeeks

        let logs = day.exercises.map { pe in
            let target = suggestedStartTarget(for: pe.exerciseId)
            let scaledWeight: Double = {
                guard applyingDeload && target.weight > 0 else { return target.weight }
                return ((target.weight * prescription.weightMultiplier) / 2.5).rounded() * 2.5
            }()
            let scaledSets = applyingDeload ? max(2, Int((Double(pe.targetSets) * prescription.setMultiplier).rounded())) : pe.targetSets
            let scaledRpe = applyingDeload ? prescription.targetRpe : target.rpe

            let sets = (0..<scaledSets).map { _ in
                WorkoutSetLog(type: .normal, weight: scaledWeight, reps: target.reps, rpe: scaledRpe, completed: false)
            }
            return ExerciseLog(
                exerciseId: pe.exerciseId,
                targetReps: pe.targetReps,
                targetRpe: applyingDeload ? prescription.targetRpe : pe.targetRpe,
                restSeconds: pe.restSeconds,
                sets: sets
            )
        }
        activeWorkout = WorkoutSession(
            programId: activeProgram.id,
            dayId: day.id,
            name: day.name,
            startedAt: Date(),
            warmupId: day.warmupId,
            cooldownId: day.cooldownId,
            exercises: logs
        )
        currentExerciseIndex = 0
        currentSetIndex = 0
    }

    public func completeCurrentSet(weightKg: Double, reps: Int, rpe: Double? = nil) {
        guard var w = activeWorkout,
              w.exercises.indices.contains(currentExerciseIndex),
              w.exercises[currentExerciseIndex].sets.indices.contains(currentSetIndex) else { return }

        let exId = w.exercises[currentExerciseIndex].exerciseId
        w.exercises[currentExerciseIndex].sets[currentSetIndex].weight = weightKg
        w.exercises[currentExerciseIndex].sets[currentSetIndex].reps = reps
        w.exercises[currentExerciseIndex].sets[currentSetIndex].rpe = rpe
        w.exercises[currentExerciseIndex].sets[currentSetIndex].completed = true
        activeWorkout = w

        // Persist locally on Watch SE so locker-mode workouts remember real weights
        lastPerformanceByExercise[exId] = WatchLastPerformance(
            exerciseId: exId,
            weightKg: weightKg,
            reps: reps,
            rpe: rpe,
            updatedAt: Date()
        )
        saveLastPerformances()

        // Advance cursor to next incomplete set
        if currentSetIndex + 1 < w.exercises[currentExerciseIndex].sets.count {
            currentSetIndex += 1
        } else if currentExerciseIndex + 1 < w.exercises.count {
            currentExerciseIndex += 1
            currentSetIndex = 0
        }
    }

    public func swapCurrentExercise(to newExerciseId: String) {
        guard var w = activeWorkout,
              w.exercises.indices.contains(currentExerciseIndex),
              let newEx = catalog.exerciseById[newExerciseId] else { return }
        w.exercises[currentExerciseIndex].exerciseId = newExerciseId
        w.exercises[currentExerciseIndex].restSeconds = newEx.defaultRestSeconds
        let target = suggestedStartTarget(for: newExerciseId)
        w.exercises[currentExerciseIndex].sets = w.exercises[currentExerciseIndex].sets.map { s in
            s.completed ? s : WorkoutSetLog(id: s.id, type: s.type, weight: target.weight, reps: target.reps, rpe: target.rpe, completed: false)
        }
        activeWorkout = w
    }

    public func recommendedMotionProfile(for exerciseId: String) -> ExerciseMotionProfile {
        let lower = exerciseId.lowercased()
        if lower.contains("curl") { return .curlArc }
        if lower.contains("row") || lower.contains("pull") || lower.contains("face-pull") { return .horizontalPull }
        if lower.contains("squat") || lower.contains("leg") || lower.contains("lunge") || lower.contains("calf") { return .lowerBody }
        return .verticalPress
    }

    public func syncComplicationSnapshot(weeklyWorkouts: Int) {
        let nextTitle = activeProgram.days.first?.name ?? "Antrenman"
        let snap = WatchComplicationSnapshot(
            gymName: activeGym.name.components(separatedBy: "(").first?.trimmingCharacters(in: .whitespaces) ?? "Berlika",
            nextDayTitle: nextTitle,
            weeklyWorkouts: weeklyWorkouts,
            readinessScore: morningReadiness?.score,
            isClosedToday: isClosedToday
        )
        snap.save()
    }

    public func finishAndQueueForIPhone(calories: Int, avgHr: Int?) {
        guard var w = activeWorkout else { return }
        let end = Date()
        w.endedAt = end
        w.durationSeconds = max(60, Int(end.timeIntervalSince(w.startedAt)))
        w.estimatedCalories = calories
        w.avgHeartRate = avgHr

        if WCSession.isSupported(), WCSession.default.activationState == .activated,
           let data = try? JSONEncoder().encode(w) {
            WCSession.default.transferUserInfo(["standaloneWorkout": data])
        }
        activeWorkout = nil
    }
}
