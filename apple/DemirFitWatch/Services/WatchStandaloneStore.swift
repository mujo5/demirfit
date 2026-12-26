import DemirFitCore
import Foundation
import WatchConnectivity

/// Allows running a full Berlika Spor Tesisi workout directly on Apple Watch with iPhone left in the locker.
@MainActor
public final class WatchStandaloneStore: ObservableObject {
    public static let shared = WatchStandaloneStore()
    public let catalog = CatalogRepository.shared

    @Published public var activeGym: GymFacility
    @Published public var activeProgram: Program
    @Published public var activeWorkout: WorkoutSession?
    @Published public var currentExerciseIndex: Int = 0
    @Published public var currentSetIndex: Int = 0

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

    public func startDay(_ day: ProgramDay) {
        let logs = day.exercises.map { pe in
            let sets = (0..<pe.targetSets).map { _ in
                WorkoutSetLog(type: .normal, weight: 20, reps: 10, completed: false)
            }
            return ExerciseLog(
                exerciseId: pe.exerciseId,
                targetReps: pe.targetReps,
                targetRpe: pe.targetRpe,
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

    public func completeCurrentSet(weightKg: Double, reps: Int) {
        guard var w = activeWorkout,
              w.exercises.indices.contains(currentExerciseIndex),
              w.exercises[currentExerciseIndex].sets.indices.contains(currentSetIndex) else { return }

        w.exercises[currentExerciseIndex].sets[currentSetIndex].weight = weightKg
        w.exercises[currentExerciseIndex].sets[currentSetIndex].reps = reps
        w.exercises[currentExerciseIndex].sets[currentSetIndex].completed = true
        activeWorkout = w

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
        activeWorkout = w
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
