import DemirFitCore
import Foundation

@MainActor
public final class AppStore: ObservableObject {
    public let catalog = CatalogRepository.shared

    @Published public var activeProgramId: String = "ppl-hypertrophy"
    @Published public var nextDayIndex: Int = 0
    @Published public var activeGymId: String = "berlika-meram"
    @Published public var savedGyms: [GymFacility]
    @Published public var customPrograms: [Program] = []
    @Published public var gymProfile: GymProfile
    @Published public var sessions: [WorkoutSession] = []
    @Published public var activeWorkout: WorkoutSession?
    @Published public var measurements: [BodyMeasurement] = []
    @Published public var nutritionEntries: [NutritionEntry] = []
    @Published public var waterByDate: [String: Int] = [:]
    @Published public var nutritionTargets = DailyNutritionTargets()
    @Published public var userBiometrics = UserBiometrics()
    @Published public var restEndDate: Date?

    private let storageKey = "demirfit_ios_state_v2"

    public struct Snapshot: Codable {
        var activeProgramId: String
        var nextDayIndex: Int
        var activeGymId: String
        var savedGyms: [GymFacility]
        var customPrograms: [Program]
        var gymProfile: GymProfile
        var sessions: [WorkoutSession]
        var measurements: [BodyMeasurement]
        var nutritionEntries: [NutritionEntry]
        var waterByDate: [String: Int]
        var nutritionTargets: DailyNutritionTargets
        var userBiometrics: UserBiometrics?
    }

    public init() {
        let initialGyms = CatalogRepository.shared.gyms
        self.savedGyms = initialGyms
        let berlika = initialGyms.first(where: { $0.id == "berlika-meram" }) ?? initialGyms[0]
        self.activeGymId = berlika.id
        self.gymProfile = berlika.toGymProfile()
        load()
        WatchConnectivityManager.shared.onCompletedSetFromWatch = { [weak self] event in
            Task { @MainActor in
                self?.handleWatchCompletedSet(event)
            }
        }
        WatchConnectivityManager.shared.onStandaloneWorkoutReceived = { [weak self] session in
            Task { @MainActor in
                self?.sessions.append(session)
                self?.persist()
            }
        }
    }

    public var allPrograms: [Program] {
        customPrograms + catalog.programs
    }

    public var activeGym: GymFacility {
        savedGyms.first(where: { $0.id == activeGymId }) ?? savedGyms[0]
    }

    public func persist() {
        let snap = Snapshot(
            activeProgramId: activeProgramId,
            nextDayIndex: nextDayIndex,
            activeGymId: activeGymId,
            savedGyms: savedGyms,
            customPrograms: customPrograms,
            gymProfile: gymProfile,
            sessions: sessions,
            measurements: measurements,
            nutritionEntries: nutritionEntries,
            waterByDate: waterByDate,
            nutritionTargets: nutritionTargets,
            userBiometrics: userBiometrics
        )
        if let data = try? JSONEncoder().encode(snap) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            return
        }
        activeProgramId = snap.activeProgramId
        nextDayIndex = snap.nextDayIndex
        activeGymId = snap.activeGymId
        savedGyms = snap.savedGyms.isEmpty ? catalog.gyms : snap.savedGyms
        customPrograms = snap.customPrograms
        gymProfile = snap.gymProfile
        sessions = snap.sessions
        measurements = snap.measurements
        nutritionEntries = snap.nutritionEntries
        waterByDate = snap.waterByDate
        nutritionTargets = snap.nutritionTargets
        if let bio = snap.userBiometrics { userBiometrics = bio }
    }

    public var currentProgram: Program {
        allPrograms.first(where: { $0.id == activeProgramId }) ?? allPrograms[0]
    }

    public var nextProgramDay: ProgramDay {
        let prog = currentProgram
        return prog.days[nextDayIndex % prog.days.count]
    }

    public func selectGym(_ gymId: String) {
        guard let gym = savedGyms.first(where: { $0.id == gymId }) else { return }
        activeGymId = gym.id
        gymProfile = gym.toGymProfile()
        persist()
    }

    public func verifyEquipment(_ equipmentId: String, exists: Bool) {
        guard let idx = savedGyms.firstIndex(where: { $0.id == activeGymId }) else { return }
        let g = savedGyms[idx]
        var avail = Set(g.availableEquipmentIds)
        var verified = Set(g.verifiedEquipmentIds)
        var unverified = Set(g.unverifiedEquipmentIds)
        unverified.remove(equipmentId)
        if exists {
            avail.insert(equipmentId)
            verified.insert(equipmentId)
        } else {
            avail.remove(equipmentId)
            verified.remove(equipmentId)
        }
        let updated = GymFacility(
            id: g.id,
            name: g.name,
            city: g.city,
            address: g.address,
            phone: g.phone,
            sourceUrl: g.sourceUrl,
            hours: g.hours,
            closedDays: g.closedDays,
            equipmentBrand: g.equipmentBrand,
            analysisSummary: g.analysisSummary,
            recoveryAmenities: g.recoveryAmenities,
            verifiedEquipmentIds: Array(verified),
            unverifiedEquipmentIds: Array(unverified),
            availableEquipmentIds: Array(avail),
            isCustom: g.isCustom
        )
        savedGyms[idx] = updated
        gymProfile = updated.toGymProfile()
        persist()
    }

    public func generateAndActivateProgram(daysPerWeek: Int = 4, goal: TrainingGoal = .hypertrophy, includeCardio: Bool = true) {
        let prog = ProgramGeneratorEngine.generateProgram(
            for: activeGym,
            daysPerWeek: daysPerWeek,
            goal: goal,
            includeCardio: includeCardio,
            catalog: catalog
        )
        customPrograms.removeAll { $0.id == prog.id }
        customPrograms.insert(prog, at: 0)
        activeProgramId = prog.id
        nextDayIndex = 0
        persist()
    }

    public func applyBiometricsTargets(_ bio: UserBiometrics) {
        userBiometrics = bio
        nutritionTargets = TDEEEngine.calculate(bio).targets
        persist()
    }

    public func startWorkout(program: Program, day: ProgramDay) {
        let logs = day.exercises.map { pe -> ExerciseLog in
            let ex = catalog.exerciseById[pe.exerciseId]
            let suggestion = ex.flatMap { ProgressiveOverloadEngine.suggestNextTarget(for: $0, history: sessions) }
            let weight = suggestion?.suggestedWeightKg ?? 20.0
            let reps = suggestion?.suggestedReps ?? 10
            let sets = (0..<pe.targetSets).map { _ in
                WorkoutSetLog(
                    type: pe.supersetGroup != nil ? .superset : .normal,
                    weight: weight,
                    reps: reps
                )
            }
            return ExerciseLog(
                exerciseId: pe.exerciseId,
                targetReps: pe.targetReps,
                targetRpe: pe.targetRpe,
                restSeconds: pe.restSeconds,
                supersetGroup: pe.supersetGroup,
                sets: sets
            )
        }

        let session = WorkoutSession(
            programId: program.id,
            dayId: day.id,
            name: day.name,
            startedAt: Date(),
            warmupId: day.warmupId,
            cooldownId: day.cooldownId,
            exercises: logs
        )
        activeWorkout = session
        syncToWatchAndLiveActivity(isStart: true)
    }

    public func toggleSetCompleted(exerciseLogId: String, setId: String) {
        guard var workout = activeWorkout,
              let eIdx = workout.exercises.firstIndex(where: { $0.id == exerciseLogId }),
              let sIdx = workout.exercises[eIdx].sets.firstIndex(where: { $0.id == setId }) else {
            return
        }
        let nextState = !workout.exercises[eIdx].sets[sIdx].completed
        workout.exercises[eIdx].sets[sIdx].completed = nextState
        activeWorkout = workout

        if nextState {
            restEndDate = Date().addingTimeInterval(TimeInterval(workout.exercises[eIdx].restSeconds))
        }
        syncToWatchAndLiveActivity(isStart: false)
    }

    public func swapExercise(exerciseLogId: String, newExerciseId: String) {
        guard var workout = activeWorkout,
              let eIdx = workout.exercises.firstIndex(where: { $0.id == exerciseLogId }),
              let newEx = catalog.exerciseById[newExerciseId] else {
            return
        }
        workout.exercises[eIdx].exerciseId = newExerciseId
        workout.exercises[eIdx].restSeconds = newEx.defaultRestSeconds
        activeWorkout = workout
        syncToWatchAndLiveActivity(isStart: false)
    }

    public func finishWorkout() async {
        guard var workout = activeWorkout else { return }
        let endDate = Date()
        workout.endedAt = endDate
        workout.durationSeconds = max(60, Int(endDate.timeIntervalSince(workout.startedAt)))
        let completedSets = workout.exercises.reduce(0) { $0 + $1.sets.filter { $0.completed && $0.type != .warmup }.count }
        workout.estimatedCalories = max(50, WatchConnectivityManager.shared.liveCaloriesKcal ?? (completedSets * 18 + workout.durationSeconds / 15))
        workout.avgHeartRate = WatchConnectivityManager.shared.liveHeartRateBpm

        sessions.append(workout)
        activeWorkout = nil
        restEndDate = nil
        nextDayIndex = (nextDayIndex + 1) % currentProgram.days.count
        persist()

        try? await HealthKitManager.shared.saveStrengthWorkout(
            startDate: workout.startedAt,
            endDate: endDate,
            activeCaloriesKcal: Double(workout.estimatedCalories)
        )
        await LiveActivityManager.shared.end()
    }

    public func handleWatchCompletedSet(_ event: WatchSyncPayload.CompletedSetEvent) {
        guard var workout = activeWorkout,
              let eIdx = workout.exercises.firstIndex(where: { $0.exerciseId == event.exerciseId }),
              workout.exercises[eIdx].sets.indices.contains(event.setIndex) else {
            return
        }
        workout.exercises[eIdx].sets[event.setIndex].weight = event.weightKg
        workout.exercises[eIdx].sets[event.setIndex].reps = event.reps
        workout.exercises[eIdx].sets[event.setIndex].completed = true
        activeWorkout = workout
        restEndDate = Date().addingTimeInterval(TimeInterval(workout.exercises[eIdx].restSeconds))
        syncToWatchAndLiveActivity(isStart: false)
    }

    public func syncToWatchAndLiveActivity(isStart: Bool) {
        guard let workout = activeWorkout else { return }
        let nextPair = workout.exercises.compactMap { exLog -> (ExerciseLog, Int, WorkoutSetLog)? in
            guard let idx = exLog.sets.firstIndex(where: { !$0.completed }) else { return nil }
            return (exLog, idx, exLog.sets[idx])
        }.first

        let ex = nextPair.flatMap { catalog.exerciseById[$0.0.exerciseId] }
        let eq = ex.flatMap { catalog.equipmentById[$0.equipmentId] }

        // Build last-performance cache so Apple Watch SE starts with real weights even when iPhone stays in the locker.
        var lastPerfMap: [String: WatchLastPerformance] = [:]
        for session in sessions where session.endedAt != nil {
            for exLog in session.exercises {
                if let best = exLog.sets.filter({ $0.completed && $0.type != .warmup }).last {
                    lastPerfMap[exLog.exerciseId] = WatchLastPerformance(
                        exerciseId: exLog.exerciseId,
                        weightKg: best.weight,
                        reps: best.reps,
                        rpe: best.rpe,
                        updatedAt: session.endedAt ?? session.startedAt
                    )
                }
            }
        }

        let payload = WatchSyncPayload(
            workoutId: workout.id,
            workoutName: workout.name,
            currentExerciseId: ex?.id,
            currentExerciseName: ex?.name ?? "Tamamlandı",
            machineSetupSummary: eq?.setupSummary ?? "",
            currentSetNumber: (nextPair?.1 ?? 0) + 1,
            totalSetsInExercise: nextPair?.0.sets.count ?? 1,
            targetWeightKg: nextPair?.2.weight ?? 0,
            targetReps: nextPair?.2.reps ?? 0,
            restEndTimestamp: restEndDate,
            heartRateBpm: WatchConnectivityManager.shared.liveHeartRateBpm,
            deviceProfile: .appleWatchSE,
            lastPerformanceMap: lastPerfMap
        )
        WatchConnectivityManager.shared.sendSyncPayload(payload)

        let state = DemirFitWorkoutAttributes.ContentState(
            exerciseName: ex?.name ?? workout.name,
            setSummary: nextPair.map { "Set \($0.1 + 1): \(Int($0.2.weight)) kg × \($0.2.reps)" } ?? "Tamamlandı",
            setupHint: eq?.setupSummary ?? "Hazır",
            restEndDate: restEndDate,
            heartRateBpm: WatchConnectivityManager.shared.liveHeartRateBpm ?? 132
        )

        if isStart {
            LiveActivityManager.shared.start(workoutName: workout.name, state: state)
        } else {
            Task { await LiveActivityManager.shared.update(state: state) }
        }
    }

    public func applyProfilePreset(_ preset: GymProfilePreset) {
        gymProfile = EquipmentMatcherEngine.presetProfile(preset, catalog: catalog)
        persist()
    }

    public func toggleEquipment(_ equipmentId: String) {
        let currentlyOn = gymProfile.availableEquipmentIds.contains(equipmentId)
        verifyEquipment(equipmentId, exists: !currentlyOn)
    }

    public func addWater(ml: Int) {
        let key = Self.todayKey()
        waterByDate[key, default: 0] += ml
        persist()
    }

    public func addMeal(name: String, calories: Int, protein: Int, carbs: Int, fat: Int) {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        nutritionEntries.append(NutritionEntry(
            dateKey: Self.todayKey(),
            name: name,
            calories: calories,
            proteinG: protein,
            carbsG: carbs,
            fatG: fat,
            timeString: fmt.string(from: Date())
        ))
        persist()
    }

    public func addMeasurement(_ m: BodyMeasurement) {
        measurements.append(m)
        persist()
        Task { try? await HealthKitManager.shared.saveBodyWeightKg(m.weightKg, date: m.date) }
    }

    public static func todayKey() -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt.string(from: Date())
    }
}
