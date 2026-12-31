import DemirFitCore
import Foundation

public struct CardioRecoveryEntry: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var dateKey: String
    public var type: String // "swim_25m" | "sauna_hamam" | "cardio" | "reformer"
    public var title: String
    public var durationMinutes: Int
    public var laps: Int?
    public var meters: Int?
    public var calories: Int

    public init(
        id: String = UUID().uuidString,
        dateKey: String,
        type: String,
        title: String,
        durationMinutes: Int,
        laps: Int? = nil,
        meters: Int? = nil,
        calories: Int = 0
    ) {
        self.id = id
        self.dateKey = dateKey
        self.type = type
        self.title = title
        self.durationMinutes = durationMinutes
        self.laps = laps
        self.meters = meters
        self.calories = calories
    }
}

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
    @Published public var lastFinishedSession: WorkoutSession?
    @Published public var measurements: [BodyMeasurement] = []
    @Published public var nutritionEntries: [NutritionEntry] = []
    @Published public var waterByDate: [String: Int] = [:]
    @Published public var nutritionTargets = DailyNutritionTargets()
    @Published public var userBiometrics = UserBiometrics()
    @Published public var restEndDate: Date?

    // v11 Flagship Native State
    @Published public var mesocycle = MesocycleState(name: "Antrenman Blok 1", totalWeeks: 5, currentWeek: 1, isDeloadActive: false)
    @Published public var exerciseNotes: [String: String] = [:]
    @Published public var readinessInput = SEReadinessInput(hrvMs: 54, restingHrBpm: 58, sleepHours: 7.5, baselineHrvMs: 50, baselineRhrBpm: 59)
    @Published public var bloodPressureLogs: [BloodPressureLog] = []
    @Published public var cardioRecoveryLogs: [CardioRecoveryEntry] = []
    @Published public var voiceCoachEnabled: Bool = true
    @Published public var bypassReadinessAutoReg: Bool = false
    @Published public var recentPrBanner: String?
    @Published public var wearableMode: WearableMode = .phoneOnly
    @Published public var hasCompletedSetup: Bool = false
    @Published public var checkIns: [GymCheckIn] = []
    @Published public var gymQrBindings: [String: String] = [:]
    @Published public var pendingCheckInBrief: GymCheckInBrief?
    @Published public var pendingScannedMachineId: String?
    @Published public var swimLogs: [SwimSessionLog] = []
    @Published public var preferredPoolLength: SwimPoolLength = .m25
    @Published public var css400Sec: Int = 460
    @Published public var css200Sec: Int = 215
    @Published public var jointGuards: Set<JointGuard> = []

    private var restMonitorTask: Task<Void, Never>?
    private var lastTenSecSpokenFor: Date?
    private var lastDoneSpokenFor: Date?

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
        var mesocycle: MesocycleState?
        var exerciseNotes: [String: String]?
        var readinessInput: SEReadinessInput?
        var bloodPressureLogs: [BloodPressureLog]?
        var cardioRecoveryLogs: [CardioRecoveryEntry]?
        var voiceCoachEnabled: Bool?
        var wearableMode: WearableMode?
        var hasCompletedSetup: Bool?
        var checkIns: [GymCheckIn]?
        var gymQrBindings: [String: String]?
        var swimLogs: [SwimSessionLog]?
        var preferredPoolLength: SwimPoolLength?
        var css400Sec: Int?
        var css200Sec: Int?
        var jointGuards: [JointGuard]?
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

    public var isClosedToday: Bool {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "tr_TR")
        fmt.dateFormat = "EEEE"
        let today = fmt.string(from: Date()).lowercased(with: Locale(identifier: "tr_TR"))
        return activeGym.closedDays.contains { $0.lowercased(with: Locale(identifier: "tr_TR")) == today }
    }

    public var latestBloodPressure: BloodPressureLog? {
        bloodPressureLogs.sorted { $0.date > $1.date }.first
    }

    public var recommendedDayForToday: AdaptiveDayRecommendation {
        SmartCoachEngine.recommendNextDay(
            program: currentProgram,
            sessions: sessions,
            readinessInput: readinessInput,
            catalog: catalog
        )
    }

    public var todayNutritionPrescription: DailyNutritionPrescription {
        let todayKey = Self.todayKey()
        let cal = Calendar.current
        let didStrengthToday = sessions.contains { $0.endedAt != nil && cal.isDateInToday($0.startedAt) }
        let isStrengthDay = activeWorkout != nil || didStrengthToday
        let todayCardio = cardioRecoveryLogs.filter { $0.dateKey == todayKey }
        let hadSwimToday = swimLogs.contains { $0.dateKey == todayKey }
        let hadCardioOrSwim = hadSwimToday || todayCardio.contains { $0.type == "swim_25m" || $0.type == "cardio" || $0.type == "reformer" }
        let saunaCount = todayCardio.filter { $0.type == "sauna_hamam" }.count
        return SmartCoachEngine.dailyNutritionPrescription(
            biometrics: userBiometrics,
            baseTargets: nutritionTargets,
            isStrengthDay: isStrengthDay,
            hadCardioOrSwim: hadCardioOrSwim,
            saunaCount: saunaCount
        )
    }

    public var weeklyCoachReport: WeeklyCoachReport {
        SmartCoachEngine.weeklyCoachCheckIn(
            sessions: sessions,
            measurements: measurements,
            catalog: catalog
        )
    }

    private func makeSnapshot() -> Snapshot {
        Snapshot(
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
            userBiometrics: userBiometrics,
            mesocycle: mesocycle,
            exerciseNotes: exerciseNotes,
            readinessInput: readinessInput,
            bloodPressureLogs: bloodPressureLogs,
            cardioRecoveryLogs: cardioRecoveryLogs,
            voiceCoachEnabled: voiceCoachEnabled,
            wearableMode: wearableMode,
            hasCompletedSetup: hasCompletedSetup,
            checkIns: checkIns,
            gymQrBindings: gymQrBindings,
            swimLogs: swimLogs,
            preferredPoolLength: preferredPoolLength,
            css400Sec: css400Sec,
            css200Sec: css200Sec,
            jointGuards: Array(jointGuards)
        )
    }

    public func persist() {
        let snap = makeSnapshot()
        if let data = try? JSONEncoder().encode(snap) {
            UserDefaults.standard.set(data, forKey: storageKey)
            DemirFitSQLiteStore.shared.saveSnapshotData(
                data,
                sessions: sessions,
                swimLogs: swimLogs,
                checkIns: checkIns
            )
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let backupDir = docs.appendingPathComponent("DemirFitBackups", isDirectory: true)
            try? FileManager.default.createDirectory(at: backupDir, withIntermediateDirectories: true)
            try? data.write(to: backupDir.appendingPathComponent("demirfit_latest_backup.json"), options: .atomic)
        }
    }

    public func exportBackupData() -> Data? {
        let backup = DemirFitUniversalBackup(
            platform: "ios",
            activeGymId: activeGymId,
            savedGyms: savedGyms,
            sessions: sessions,
            measurements: measurements,
            waterByDate: waterByDate,
            exerciseNotes: exerciseNotes,
            bloodPressureLogs: bloodPressureLogs,
            swimLogs: swimLogs,
            checkIns: checkIns,
            jointGuards: Array(jointGuards),
            wearableMode: wearableMode
        )
        return DemirFitUniversalBackup.encodeISO8601(backup)
    }

    public func importBackupData(_ data: Data) throws {
        if let uni = DemirFitUniversalBackup.decodeISO8601(data) {
            if !uni.savedGyms.isEmpty {
                savedGyms = uni.savedGyms
                activeGymId = uni.savedGyms.contains(where: { $0.id == uni.activeGymId }) ? uni.activeGymId : uni.savedGyms[0].id
                gymProfile = activeGym.toGymProfile()
            }
            sessions = uni.sessions
            measurements = uni.measurements
            waterByDate = uni.waterByDate
            exerciseNotes = uni.exerciseNotes
            bloodPressureLogs = uni.bloodPressureLogs
            swimLogs = uni.swimLogs
            checkIns = uni.checkIns
            jointGuards = Set(uni.jointGuards)
            if let wm = uni.wearableMode { wearableMode = wm }
            persist()
            return
        }
        let snap = try JSONDecoder().decode(Snapshot.self, from: data)
        applySnapshot(snap)
        persist()
    }

    private func applySnapshot(_ snap: Snapshot) {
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
        if let meso = snap.mesocycle { mesocycle = meso }
        if let notes = snap.exerciseNotes { exerciseNotes = notes }
        if let r = snap.readinessInput { readinessInput = r }
        if let bp = snap.bloodPressureLogs { bloodPressureLogs = bp }
        if let cr = snap.cardioRecoveryLogs { cardioRecoveryLogs = cr }
        if let vc = snap.voiceCoachEnabled { voiceCoachEnabled = vc }
        if let wm = snap.wearableMode { wearableMode = wm }
        if let done = snap.hasCompletedSetup { hasCompletedSetup = done }
        if let ci = snap.checkIns { checkIns = ci }
        if let bindings = snap.gymQrBindings { gymQrBindings = bindings }
        if let sl = snap.swimLogs { swimLogs = sl }
        if let pl = snap.preferredPoolLength { preferredPoolLength = pl }
        if let c4 = snap.css400Sec { css400Sec = c4 }
        if let c2 = snap.css200Sec { css200Sec = c2 }
        if let jg = snap.jointGuards { jointGuards = Set(jg) }
    }

    public func toggleJointGuard(_ item: JointGuard) {
        if jointGuards.contains(item) {
            jointGuards.remove(item)
        } else {
            jointGuards.insert(item)
        }
        persist()
    }

    public var hasRecentUpperBodyFatigue: Bool {
        let cutoff = Date().addingTimeInterval(-24 * 3600)
        let upperMuscles: Set<String> = ["chest", "lats", "upper_back", "front_delts", "side_delts", "rear_delts"]
        for s in sessions where s.endedAt != nil && s.startedAt >= cutoff {
            for exLog in s.exercises {
                guard let ex = catalog.exerciseById[exLog.exerciseId] else { continue }
                if ex.primaryMuscles.contains(where: { upperMuscles.contains($0) }) {
                    return true
                }
            }
        }
        return false
    }

    public func addSwimLog(_ log: SwimSessionLog) {
        swimLogs.insert(log, at: 0)
        swimLogs.sort { $0.date > $1.date }
        persist()
    }

    public func deleteSwimLog(id: String) {
        swimLogs.removeAll { $0.id == id }
        persist()
    }

    public func updateSwimPreferences(poolLength: SwimPoolLength, css400: Int, css200: Int) {
        preferredPoolLength = poolLength
        css400Sec = css400
        css200Sec = css200
        persist()
    }

    public func syncHealthKitSwimWorkouts() async -> Int {
        let fetched = await HealthKitManager.shared.fetchRecentSwimWorkouts(limit: 25)
        let existingUUIDs = Set(swimLogs.compactMap(\.healthKitUUID))
        let newlyFound = fetched.filter { log in
            guard let uuid = log.healthKitUUID else { return false }
            return !existingUUIDs.contains(uuid)
        }
        if !newlyFound.isEmpty {
            swimLogs.append(contentsOf: newlyFound)
            swimLogs.sort { $0.date > $1.date }
            persist()
        }
        return newlyFound.count
    }

    public var monthlyCheckInCount: Int {
        let fmt = DateFormatter()
        fmt.calendar = Calendar(identifier: .gregorian)
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM"
        let key = fmt.string(from: Date())
        return checkIns.filter { fmt.string(from: $0.checkedInAt) == key }.count
    }

    public var lastCheckInForActiveGym: GymCheckIn? {
        checkIns.filter { $0.gymId == activeGymId }.sorted { $0.checkedInAt > $1.checkedInAt }.first
    }

    @discardableResult
    public func recordGymCheckIn(
        gym: GymFacility,
        isNewlyImported: Bool = false,
        source: String = "qr",
        machineId: String? = nil
    ) -> GymCheckInBrief {
        var resolvedGym = gym
        var actuallyNew = isNewlyImported
        let normalizedTarget = gym.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: Locale(identifier: "tr_TR"))

        if let existing = savedGyms.first(where: {
            $0.id == gym.id || $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: Locale(identifier: "tr_TR")) == normalizedTarget
        }) {
            resolvedGym = existing
            actuallyNew = false
        } else {
            savedGyms.append(gym)
            actuallyNew = true
        }

        activeGymId = resolvedGym.id
        gymProfile = resolvedGym.toGymProfile()
        hasCompletedSetup = true

        let entry = GymCheckIn(
            gymId: resolvedGym.id,
            gymName: resolvedGym.name,
            checkedInAt: Date(),
            source: source,
            machineId: machineId
        )
        checkIns.insert(entry, at: 0)
        persist()

        let rec = recommendedDayForToday
        return GymSetupEngine.buildCheckInBrief(
            gym: resolvedGym,
            isNewlyImported: actuallyNew,
            checkIns: checkIns,
            sessions: sessions,
            readinessInput: readinessInput,
            recommendedDay: rec
        )
    }

    public func bindExternalTurnstileQR(fingerprint: String, toGymId: String) -> GymCheckInBrief? {
        guard let target = savedGyms.first(where: { $0.id == toGymId }) else { return nil }
        gymQrBindings[fingerprint] = target.id
        return recordGymCheckIn(gym: target, isNewlyImported: false, source: "turnstile_qr")
    }

    public func handleIncomingURL(_ url: URL) {
        guard let parsed = GymSetupEngine.parseScannedQR(url.absoluteString, catalog: catalog) else { return }
        switch parsed {
        case .gymShare(let gym):
            pendingCheckInBrief = recordGymCheckIn(gym: gym, isNewlyImported: true, source: "deeplink")
        case .machine(let eqId, let gymId):
            if let gymId, let g = savedGyms.first(where: { $0.id == gymId }) {
                selectGym(g.id)
            }
            pendingScannedMachineId = eqId
        case .externalTurnstile(let fp, _):
            if let boundGymId = gymQrBindings[fp], let g = savedGyms.first(where: { $0.id == boundGymId }) {
                pendingCheckInBrief = recordGymCheckIn(gym: g, isNewlyImported: false, source: "turnstile_qr")
            }
        }
    }

    public func syncHealthKitBiometrics() async {
        await HealthKitManager.shared.fetchMorningReadinessMetrics()
        var changed = false
        var updated = readinessInput
        if let hrv = HealthKitManager.shared.latestHrvMs, hrv > 0 {
            updated = SEReadinessInput(
                hrvMs: hrv.rounded(),
                restingHrBpm: updated.restingHrBpm,
                sleepHours: updated.sleepHours,
                baselineHrvMs: updated.baselineHrvMs,
                baselineRhrBpm: updated.baselineRhrBpm
            )
            changed = true
        }
        if let rhr = HealthKitManager.shared.latestRestingHrBpm, rhr > 0 {
            updated = SEReadinessInput(
                hrvMs: updated.hrvMs,
                restingHrBpm: rhr.rounded(),
                sleepHours: updated.sleepHours,
                baselineHrvMs: updated.baselineHrvMs,
                baselineRhrBpm: updated.baselineRhrBpm
            )
            changed = true
        }
        if let sleep = HealthKitManager.shared.latestSleepHours, sleep > 0 {
            updated = SEReadinessInput(
                hrvMs: updated.hrvMs,
                restingHrBpm: updated.restingHrBpm,
                sleepHours: sleep,
                baselineHrvMs: updated.baselineHrvMs,
                baselineRhrBpm: updated.baselineRhrBpm
            )
            changed = true
        }
        if changed {
            readinessInput = updated
            persist()
        }
    }

    private func load() {
        if let sqlData = DemirFitSQLiteStore.shared.loadLatestSnapshotData(),
           let snap = try? JSONDecoder().decode(Snapshot.self, from: sqlData) {
            applySnapshot(snap)
            return
        }
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            return
        }
        applySnapshot(snap)
        DemirFitSQLiteStore.shared.saveSnapshotData(data, sessions: sessions, swimLogs: swimLogs, checkIns: checkIns)
    }

    public func executeVoiceCommand(_ cmd: VoiceWorkoutCommand) -> String {
        guard let workout = activeWorkout else { return "Aktif antrenman yok" }
        let nextPair = workout.exercises.compactMap { exLog -> (ExerciseLog, WorkoutSetLog)? in
            guard let st = exLog.sets.first(where: { !$0.completed }) else { return nil }
            return (exLog, st)
        }.first

        switch cmd {
        case .logSet(let weight, let reps):
            guard let (exLog, st) = nextPair else { return "Açık set kalmadı" }
            updateSet(exerciseLogId: exLog.id, setId: st.id, weight: weight, reps: reps)
            toggleSetCompleted(exerciseLogId: exLog.id, setId: st.id)
            let wStr = weight.map { "\(formatKgValue($0)) kg" } ?? "\(formatKgValue(st.weight)) kg"
            let rStr = reps.map { "\($0) tekrar" } ?? "\(st.reps) tekrar"
            return "Kaydedildi: \(wStr) × \(rStr)"
        case .completeCurrentSet:
            guard let (exLog, st) = nextPair else { return "Açık set kalmadı" }
            toggleSetCompleted(exerciseLogId: exLog.id, setId: st.id)
            return "Set tamamlandı ✓"
        case .adjustRest(let delta):
            adjustRest(deltaSeconds: delta)
            return delta >= 0 ? "Dinlenme +\(delta)sn" : "Dinlenme \(delta)sn"
        case .skipRest:
            skipRest()
            return "Dinlenme geçildi"
        case .repeatNextCue:
            if let (exLog, _) = nextPair {
                speakCurrentExerciseCue(exerciseLogId: exLog.id)
                return "Sıradaki set seslendirildi"
            }
            return "Tüm setler bitti"
        case .swapBusyMachine:
            return "Alternatifler açıldı"
        }
    }

    private func formatKgValue(_ v: Double) -> String {
        v.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(v)) : String(format: "%.1f", v)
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

    public func saveCustomGym(_ gym: GymFacility, activate: Bool = true) {
        if let idx = savedGyms.firstIndex(where: { $0.id == gym.id }) {
            savedGyms[idx] = gym
        } else {
            savedGyms.insert(gym, at: 0)
        }
        if activate {
            activeGymId = gym.id
            gymProfile = gym.toGymProfile()
        }
        persist()
    }

    public func deleteCustomGym(id: String) {
        guard savedGyms.count > 1 else { return }
        savedGyms.removeAll { $0.id == id }
        if activeGymId == id, let fallback = savedGyms.first {
            activeGymId = fallback.id
            gymProfile = fallback.toGymProfile()
        }
        persist()
    }

    public func setWearableMode(_ mode: WearableMode) {
        wearableMode = mode
        persist()
    }

    public func completeGymSetupWizard(
        gym: GymFacility,
        wearable: WearableMode,
        goal: TrainingGoal,
        daysPerWeek: Int,
        biometrics: UserBiometrics
    ) {
        saveCustomGym(gym, activate: true)
        wearableMode = wearable
        userBiometrics = biometrics
        nutritionTargets = TDEEEngine.calculate(biometrics).targets
        generateAndActivateProgram(daysPerWeek: daysPerWeek, goal: goal, includeCardio: true)
        hasCompletedSetup = true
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
            jointGuards: jointGuards,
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

    public func advanceMesocycleWeek() {
        mesocycle.currentWeek = (mesocycle.currentWeek % mesocycle.totalWeeks) + 1
        persist()
    }

    public func toggleDeload() {
        mesocycle.isDeloadActive.toggle()
        persist()
    }

    public func updateReadinessInput(_ input: SEReadinessInput) {
        readinessInput = input
        persist()
    }

    public func saveExerciseNote(_ note: String, for exerciseId: String) {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            exerciseNotes.removeValue(forKey: exerciseId)
        } else {
            exerciseNotes[exerciseId] = trimmed
        }
        persist()
    }

    public func previousWorkingSets(for exerciseId: String) -> [WorkoutSetLog] {
        guard let prev = sessions
            .filter({ $0.endedAt != nil })
            .sorted(by: { $0.startedAt > $1.startedAt })
            .first(where: { $0.exercises.contains(where: { $0.exerciseId == exerciseId }) }),
              let log = prev.exercises.first(where: { $0.exerciseId == exerciseId }) else {
            return []
        }
        return log.sets.filter { $0.completed && $0.type != .warmup }
    }

    public func startWorkout(program: Program, day: ProgramDay) {
        let prescription = MesocycleEngine.prescription(for: mesocycle)
        let isDeload = mesocycle.isDeloadActive || mesocycle.currentWeek >= mesocycle.totalWeeks
        let readiness = SEReadinessEngine.calculateReadiness(input: readinessInput)
        let applyReadinessScale = !bypassReadinessAutoReg && readiness.score < 65 && !isDeload

        let logs = day.exercises.map { pe -> ExerciseLog in
            let ex = catalog.exerciseById[pe.exerciseId]
            let suggestion = ex.flatMap {
                SmartCoachEngine.suggestAdjustedTarget(
                    for: $0,
                    history: sessions,
                    readinessScore: readiness.score,
                    bypassAutoReg: bypassReadinessAutoReg
                )
            }
            let baseWeight = suggestion?.suggestedWeightKg ?? (ex?.category == "bodyweight" ? 0.0 : 20.0)
            let scaledWeight: Double
            if isDeload && baseWeight > 0 {
                scaledWeight = ((baseWeight * prescription.weightMultiplier) / 2.5).rounded() * 2.5
            } else {
                scaledWeight = baseWeight
            }

            let targetSets: Int
            if isDeload {
                targetSets = max(2, Int((Double(pe.targetSets) * prescription.setMultiplier).rounded()))
            } else if applyReadinessScale {
                targetSets = max(2, pe.targetSets - 1)
            } else {
                targetSets = pe.targetSets
            }

            let reps = suggestion?.suggestedReps ?? 10
            let sets = (0..<targetSets).map { _ in
                WorkoutSetLog(
                    type: pe.supersetGroup != nil ? .superset : .normal,
                    weight: scaledWeight,
                    reps: reps,
                    rpe: isDeload ? prescription.targetRpe : pe.targetRpe
                )
            }
            return ExerciseLog(
                exerciseId: pe.exerciseId,
                targetReps: pe.targetReps,
                targetRpe: isDeload ? prescription.targetRpe : pe.targetRpe,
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
        restEndDate = nil
        restMonitorTask?.cancel()
        recentPrBanner = nil
        syncToWatchAndLiveActivity(isStart: true)

        if let first = logs.first, let firstEx = catalog.exerciseById[first.exerciseId] {
            let note = exerciseNotes[firstEx.id] ?? catalog.equipmentById[firstEx.equipmentId]?.setupSummary ?? ""
            VoiceCoachManager.shared.announceWorkoutStart(
                workoutName: day.name,
                firstExerciseName: firstEx.name,
                setupHint: note,
                targetKg: first.sets.first?.weight ?? 0,
                targetReps: first.sets.first?.reps ?? 10,
                enabled: voiceCoachEnabled
            )
        }
    }

    public func updateSet(
        exerciseLogId: String,
        setId: String,
        weight: Double? = nil,
        reps: Int? = nil,
        rpe: Double? = nil,
        type: SetType? = nil
    ) {
        guard var workout = activeWorkout,
              let eIdx = workout.exercises.firstIndex(where: { $0.id == exerciseLogId }),
              let sIdx = workout.exercises[eIdx].sets.firstIndex(where: { $0.id == setId }) else { return }
        if let weight { workout.exercises[eIdx].sets[sIdx].weight = max(0, (weight * 10).rounded() / 10) }
        if let reps { workout.exercises[eIdx].sets[sIdx].reps = max(0, reps) }
        if let rpe { workout.exercises[eIdx].sets[sIdx].rpe = rpe }
        if let type { workout.exercises[eIdx].sets[sIdx].type = type }
        activeWorkout = workout
    }

    public func addSet(exerciseLogId: String) {
        guard var workout = activeWorkout,
              let eIdx = workout.exercises.firstIndex(where: { $0.id == exerciseLogId }) else { return }
        let last = workout.exercises[eIdx].sets.last
        workout.exercises[eIdx].sets.append(WorkoutSetLog(
            type: .normal,
            weight: last?.weight ?? 20,
            reps: last?.reps ?? 10
        ))
        activeWorkout = workout
    }

    public func removeSet(exerciseLogId: String, setId: String) {
        guard var workout = activeWorkout,
              let eIdx = workout.exercises.firstIndex(where: { $0.id == exerciseLogId }) else { return }
        workout.exercises[eIdx].sets.removeAll { $0.id == setId }
        activeWorkout = workout
    }

    public func fillPreviousSets(exerciseLogId: String) {
        guard var workout = activeWorkout,
              let eIdx = workout.exercises.firstIndex(where: { $0.id == exerciseLogId }) else { return }
        let prev = previousWorkingSets(for: workout.exercises[eIdx].exerciseId)
        guard !prev.isEmpty else { return }
        for sIdx in workout.exercises[eIdx].sets.indices where !workout.exercises[eIdx].sets[sIdx].completed {
            if prev.indices.contains(sIdx) {
                workout.exercises[eIdx].sets[sIdx].weight = prev[sIdx].weight
                workout.exercises[eIdx].sets[sIdx].reps = prev[sIdx].reps
            }
        }
        activeWorkout = workout
        VoiceCoachManager.shared.hapticLight()
    }

    public func copyPreviousSet(exerciseLogId: String, setIndex: Int) {
        guard var workout = activeWorkout,
              let eIdx = workout.exercises.firstIndex(where: { $0.id == exerciseLogId }),
              workout.exercises[eIdx].sets.indices.contains(setIndex) else { return }
        let prev = previousWorkingSets(for: workout.exercises[eIdx].exerciseId)
        guard let source = prev.indices.contains(setIndex) ? prev[setIndex] : prev.last else { return }
        workout.exercises[eIdx].sets[setIndex].weight = source.weight
        workout.exercises[eIdx].sets[setIndex].reps = source.reps
        activeWorkout = workout
        VoiceCoachManager.shared.hapticLight()
    }

    public func addExercise(exerciseId: String) {
        guard var workout = activeWorkout,
              let ex = catalog.exerciseById[exerciseId] else { return }
        let sug = ProgressiveOverloadEngine.suggestNextTarget(for: ex, history: sessions)
        let w = sug?.suggestedWeightKg ?? (ex.category == "bodyweight" ? 0 : 20)
        let r = sug?.suggestedReps ?? 10
        let sets = (0..<ex.defaultSets).map { _ in WorkoutSetLog(type: .normal, weight: w, reps: r) }
        workout.exercises.append(ExerciseLog(
            exerciseId: ex.id,
            targetReps: ex.defaultRepRange,
            restSeconds: ex.defaultRestSeconds,
            sets: sets
        ))
        activeWorkout = workout
    }

    public func startQuickWorkout(name: String, firstExerciseId: String) {
        activeWorkout = WorkoutSession(
            name: name,
            startedAt: Date(),
            warmupId: "full_body",
            cooldownId: "full_stretch",
            exercises: []
        )
        restEndDate = nil
        restMonitorTask?.cancel()
        RestNotificationManager.shared.cancelRestNotification()
        recentPrBanner = nil
        addExercise(exerciseId: firstExerciseId)
        syncToWatchAndLiveActivity(isStart: true)
    }

    public func removeExercise(exerciseLogId: String) {
        guard var workout = activeWorkout else { return }
        workout.exercises.removeAll { $0.id == exerciseLogId }
        activeWorkout = workout
    }

    public func moveExercise(exerciseLogId: String, direction: Int) {
        guard var workout = activeWorkout,
              let idx = workout.exercises.firstIndex(where: { $0.id == exerciseLogId }) else { return }
        let target = idx + direction
        guard workout.exercises.indices.contains(target) else { return }
        workout.exercises.swapAt(idx, target)
        activeWorkout = workout
    }

    public func speakCurrentExerciseCue(exerciseLogId: String) {
        guard let workout = activeWorkout,
              let exLog = workout.exercises.first(where: { $0.id == exerciseLogId }),
              let ex = catalog.exerciseById[exLog.exerciseId] else { return }
        let setIdx = exLog.sets.firstIndex(where: { !$0.completed }) ?? max(0, exLog.sets.count - 1)
        let st = exLog.sets[setIdx]
        let note = exerciseNotes[ex.id] ?? catalog.equipmentById[ex.equipmentId]?.setupSummary ?? ""
        VoiceCoachManager.shared.announceExerciseBrief(
            name: ex.name,
            setupHint: note,
            targetKg: st.weight,
            targetReps: st.reps,
            setNumber: setIdx + 1,
            totalSets: exLog.sets.count,
            enabled: true
        )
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
            let exLog = workout.exercises[eIdx]
            let completedSet = exLog.sets[sIdx]
            var isNewPR = false
            if completedSet.type != .warmup && completedSet.weight > 0 && completedSet.reps > 0 {
                let prevMax = MuscleVolumeEngine.personalRecords(sessions: sessions)[exLog.exerciseId]?.maxEstimated1RM ?? 0
                let new1RM = ProgressiveOverloadEngine.estimated1RM(weightKg: completedSet.weight, reps: completedSet.reps)
                if new1RM > 0 && new1RM > prevMax {
                    isNewPR = true
                    let exName = catalog.exerciseById[exLog.exerciseId]?.name ?? exLog.exerciseId
                    let bannerText = "Yeni PR! \(exName): \(String(format: "%.1f", new1RM)) kg 1RM"
                    recentPrBanner = bannerText
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 4_500_000_000)
                        if self.recentPrBanner == bannerText {
                            self.recentPrBanner = nil
                        }
                    }
                }
            }

            let restSec = exLog.restSeconds
            let endDate = Date().addingTimeInterval(TimeInterval(restSec))
            restEndDate = endDate
            startRestVoiceMonitor(for: endDate)
            let nextExPair = workout.exercises.first(where: { $0.sets.contains { !$0.completed } })
            let nextExName = nextExPair.flatMap { catalog.exerciseById[$0.exerciseId]?.name }
            RestNotificationManager.shared.scheduleRestFinished(in: TimeInterval(restSec), nextExerciseName: nextExName)
            VoiceCoachManager.shared.hapticSuccess()
            VoiceCoachManager.shared.announceSetCompleted(
                restSeconds: restSec,
                isNewPR: isNewPR,
                enabled: voiceCoachEnabled
            )
        }
        syncToWatchAndLiveActivity(isStart: false)
    }

    private func startRestVoiceMonitor(for endDate: Date) {
        restMonitorTask?.cancel()
        restMonitorTask = Task { @MainActor in
            while !Task.isCancelled {
                guard let activeEnd = self.restEndDate, activeEnd == endDate else { return }
                let remaining = activeEnd.timeIntervalSinceNow
                if remaining <= 10 && remaining > 7 && self.lastTenSecSpokenFor != activeEnd {
                    self.lastTenSecSpokenFor = activeEnd
                    VoiceCoachManager.shared.announceRestWarningTenSeconds(enabled: self.voiceCoachEnabled)
                }
                if remaining <= 0 {
                    if self.lastDoneSpokenFor != activeEnd {
                        self.lastDoneSpokenFor = activeEnd
                        self.announceNextSetReady()
                    }
                    self.restEndDate = nil
                    return
                }
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }
    }

    private func announceNextSetReady() {
        guard let workout = activeWorkout else { return }
        let nextPair = workout.exercises.compactMap { exLog -> (ExerciseLog, Int, WorkoutSetLog)? in
            guard let idx = exLog.sets.firstIndex(where: { !$0.completed }) else { return nil }
            return (exLog, idx, exLog.sets[idx])
        }.first

        guard let (exLog, setIdx, setObj) = nextPair,
              let ex = catalog.exerciseById[exLog.exerciseId] else {
            VoiceCoachManager.shared.speak("Tüm setler tamamlandı. Antrenmanı bitirebilirsin.", enabled: voiceCoachEnabled)
            return
        }
        let note = exerciseNotes[ex.id] ?? catalog.equipmentById[ex.equipmentId]?.setupSummary ?? ""
        VoiceCoachManager.shared.announceRestFinished(
            nextExerciseName: ex.name,
            setNumber: setIdx + 1,
            targetKg: setObj.weight,
            targetReps: setObj.reps,
            setupHint: note,
            enabled: voiceCoachEnabled
        )
    }

    public func adjustRest(deltaSeconds: Int) {
        if let end = restEndDate, end > Date() {
            let next = end.addingTimeInterval(TimeInterval(deltaSeconds))
            if next > Date() {
                restEndDate = next
                startRestVoiceMonitor(for: next)
                let nextExName = activeWorkout?.exercises.first(where: { $0.sets.contains { !$0.completed } }).flatMap { catalog.exerciseById[$0.exerciseId]?.name }
                RestNotificationManager.shared.scheduleRestFinished(in: next.timeIntervalSinceNow, nextExerciseName: nextExName)
            } else {
                restMonitorTask?.cancel()
                RestNotificationManager.shared.cancelRestNotification()
                restEndDate = nil
            }
        }
    }

    public func skipRest() {
        restMonitorTask?.cancel()
        RestNotificationManager.shared.cancelRestNotification()
        restEndDate = nil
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

    public func discardWorkout() {
        activeWorkout = nil
        restEndDate = nil
        RestNotificationManager.shared.cancelRestNotification()
        Task { await LiveActivityManager.shared.end() }
    }

    public func finishWorkout() async {
        guard var workout = activeWorkout else { return }
        RestNotificationManager.shared.cancelRestNotification()
        let endDate = Date()
        workout.endedAt = endDate
        workout.durationSeconds = max(60, Int(endDate.timeIntervalSince(workout.startedAt)))
        let completedSets = workout.exercises.reduce(0) { $0 + $1.sets.filter { $0.completed && $0.type != .warmup }.count }
        workout.estimatedCalories = max(50, WatchConnectivityManager.shared.liveCaloriesKcal ?? (completedSets * 18 + workout.durationSeconds / 15))
        workout.avgHeartRate = WatchConnectivityManager.shared.liveHeartRateBpm ?? BLEHeartRateManager.shared.liveHeartRateBpm

        sessions.append(workout)
        lastFinishedSession = workout
        activeWorkout = nil
        restEndDate = nil
        nextDayIndex = (nextDayIndex + 1) % currentProgram.days.count
        persist()

        VoiceCoachManager.shared.hapticSuccess()
        VoiceCoachManager.shared.speak("Antrenman tamamlandı. Harika iş çıkardın.", enabled: voiceCoachEnabled)

        try? await HealthKitManager.shared.saveStrengthWorkout(
            startDate: workout.startedAt,
            endDate: endDate,
            activeCaloriesKcal: Double(workout.estimatedCalories)
        )
        await LiveActivityManager.shared.end()
    }

    public func deleteSession(id: String) {
        sessions.removeAll { $0.id == id }
        persist()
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
            machineSetupSummary: ex.flatMap { exerciseNotes[$0.id] } ?? eq?.setupSummary ?? "",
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

    public func addBloodPressure(systolic: Int, diastolic: Int, pulseBpm: Int? = nil) {
        let entry = BloodPressureLog(systolic: systolic, diastolic: diastolic, pulseBpm: pulseBpm, source: "manual_cuff")
        bloodPressureLogs.insert(entry, at: 0)
        persist()
        Task { try? await HealthKitManager.shared.saveBloodPressure(systolic: systolic, diastolic: diastolic) }
    }

    public func deleteBloodPressure(id: String) {
        bloodPressureLogs.removeAll { $0.id == id }
        persist()
    }

    public func addCardioRecoveryLog(_ entry: CardioRecoveryEntry) {
        cardioRecoveryLogs.insert(entry, at: 0)
        persist()
    }

    public func deleteCardioRecoveryLog(id: String) {
        cardioRecoveryLogs.removeAll { $0.id == id }
        persist()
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
