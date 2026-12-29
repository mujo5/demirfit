import Foundation

public struct AdaptiveDayRecommendation: Sendable, Equatable {
    public let day: ProgramDay
    public let avgReadinessPct: Int
    public let undertrainedMusclesTR: [String]
    public let reasonTR: String
    public let readinessScore: Int
    public let loadScaleMultiplier: Double
    public let setDelta: Int
    public let autoRegulatedNoteTR: String?
}

public struct DailyNutritionPrescription: Sendable, Equatable {
    public let isTrainingDay: Bool
    public let modeLabelTR: String
    public let calories: Int
    public let proteinG: Int
    public let carbsG: Int
    public let fatG: Int
    public let waterMl: Int
    public let coachNoteTR: String
}

public struct WeeklyCoachReport: Sendable, Equatable {
    public let activeDays7d: Int
    public let workingSets7d: Int
    public let weeklyWeightDeltaKg: Double?
    public let calorieAdjustmentKcal: Int
    public let laggingMusclesTR: [String]
    public let headlineTR: String
    public let actionNoteTR: String
}

public enum SmartCoachEngine {
    private static let majorMuscles: [String] = [
        "chest", "lats", "upper_back", "quads", "hamstrings", "glutes", "side_delts"
    ]

    public static func recommendNextDay(
        program: Program,
        sessions: [WorkoutSession],
        readinessInput: SEReadinessInput,
        catalog: CatalogRepository = .shared,
        now: Date = Date()
    ) -> AdaptiveDayRecommendation {
        let fallbackDay = program.days[0]
        let recovery = MuscleRecoveryEngine.calculateRecovery(sessions: sessions, now: now, catalog: catalog)
        let volume = MuscleVolumeEngine.weeklyMuscleVolume(sessions: sessions, referenceDate: now, days: 7, catalog: catalog)
        let readiness = SEReadinessEngine.calculateReadiness(input: readinessInput)

        let recentDayIds = Set(
            sessions
                .filter { s in
                    guard let end = s.endedAt else { return false }
                    return now.timeIntervalSince(end) < 36 * 3600
                }
                .map(\.dayId)
        )

        var bestDay = fallbackDay
        var bestScore = -Double.infinity
        var bestAvgReadiness = 100
        var bestUndertrained: [String] = []
        var bestWasRecent = false

        for day in program.days {
            var primaries = Set<String>()
            for pe in day.exercises {
                if let ex = catalog.exerciseById[pe.exerciseId] {
                    ex.primaryMuscles.forEach { primaries.insert($0) }
                }
            }
            let muscleList = primaries.isEmpty ? ["chest"] : Array(primaries)
            let readinessSum = muscleList.reduce(0) { $0 + (recovery[$1]?.readinessPercent ?? 100) }
            let avgReadiness = Int((Double(readinessSum) / Double(muscleList.count)).rounded())

            let undertrainedIds = muscleList.filter { (volume[$0]?.sets ?? 0) < 8.0 }.sorted()
            let deficitFraction = Double(undertrainedIds.count) / Double(muscleList.count)
            let deficitBonus = deficitFraction * 14.0
            let isRecent = recentDayIds.contains(day.id)
            let recencyPenalty = isRecent ? 22.0 : 0.0

            let totalScore = Double(avgReadiness) + deficitBonus - recencyPenalty
            if totalScore > bestScore {
                bestScore = totalScore
                bestDay = day
                bestAvgReadiness = avgReadiness
                bestUndertrained = undertrainedIds.prefix(2).compactMap { MuscleCatalog.labelsTR[$0] }
                bestWasRecent = isRecent
            }
        }

        let lowReadiness = readiness.score < 65
        let loadScale = lowReadiness ? 0.88 : 1.0
        let setDelta = lowReadiness ? -1 : 0
        let autoNote: String? = lowReadiness
            ? "Sabah hazırlık düşük (\(readiness.score)/100): Ağırlıklar %88'e, setler -1'e yumuşatıldı."
            : nil

        let reason: String
        if !bestUndertrained.isEmpty {
            let names = bestUndertrained.joined(separator: " ve ")
            reason = "%\(bestAvgReadiness) toparlandı; bu hafta eksik kalan \(names) hacmini dengeler."
        } else if bestWasRecent {
            reason = "Tüm günler yakın zamanda çalışıldı; en taze seçenek %\(bestAvgReadiness) hazır."
        } else {
            reason = "Kasların %\(bestAvgReadiness) dinlendi; bugün en verimli seans bu."
        }

        return AdaptiveDayRecommendation(
            day: bestDay,
            avgReadinessPct: bestAvgReadiness,
            undertrainedMusclesTR: bestUndertrained,
            reasonTR: reason,
            readinessScore: readiness.score,
            loadScaleMultiplier: loadScale,
            setDelta: setDelta,
            autoRegulatedNoteTR: autoNote
        )
    }

    public static func suggestAdjustedTarget(
        for exercise: Exercise,
        history: [WorkoutSession],
        readinessScore: Int,
        bypassAutoReg: Bool = false
    ) -> OverloadSuggestion? {
        guard let base = ProgressiveOverloadEngine.suggestNextTarget(for: exercise, history: history) else {
            return nil
        }
        guard !bypassAutoReg, readinessScore < 65, base.suggestedWeightKg > 0 else {
            return base
        }
        let scaled = max(0, ((base.suggestedWeightKg * 0.88) / 2.5).rounded() * 2.5)
        let scaledLabel = scaled.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(scaled))" : String(format: "%.1f", scaled)
        return OverloadSuggestion(
            type: .deload,
            suggestedWeightKg: scaled,
            suggestedReps: base.suggestedReps,
            previousWeightKg: base.previousWeightKg,
            previousReps: base.previousReps,
            previous1RM: base.previous1RM,
            reasonTR: "\(base.reasonTR) Düşük hazırlık (\(readinessScore)/100) için \(scaledLabel) kg önerildi."
        )
    }

    public static func dailyNutritionPrescription(
        biometrics: UserBiometrics,
        baseTargets: DailyNutritionTargets,
        isStrengthDay: Bool,
        hadCardioOrSwim: Bool,
        saunaCount: Int
    ) -> DailyNutritionPrescription {
        let proteinG = max(baseTargets.proteinG, Int((biometrics.weightKg * 2.0).rounded()))
        let calories: Int
        let carbsG: Int
        let modeLabelTR: String
        let baseNote: String

        if isStrengthDay {
            calories = baseTargets.calories + 150
            carbsG = Int((Double(baseTargets.carbsG) * 1.15).rounded())
            modeLabelTR = "Antrenman Günü (+%15 Karb)"
            baseNote = "Kuvvet seansı için glikojen ve protein yüksek tutuldu."
        } else {
            calories = max(1600, baseTargets.calories - 150)
            carbsG = max(80, Int((Double(baseTargets.carbsG) * 0.80).rounded()))
            modeLabelTR = "Dinlenme Günü (-300 kcal)"
            baseNote = "Yağ yakımını desteklemek için karbonhidrat kontrollü azaltıldı."
        }

        let fatG = max(45, (calories - (proteinG * 4) - (carbsG * 4)) / 9)
        let rawWater = baseTargets.waterMl
            + (isStrengthDay ? 600 : 0)
            + (hadCardioOrSwim ? 350 : 0)
            + (max(0, saunaCount) * 400)
        let waterMl = Int((Double(rawWater) / 250.0).rounded()) * 250

        let extraHydration = waterMl - baseTargets.waterMl
        let waterNote = extraHydration > 0 ? " Su hedefi aktiviteye göre +\(extraHydration) ml artırıldı." : ""

        return DailyNutritionPrescription(
            isTrainingDay: isStrengthDay,
            modeLabelTR: modeLabelTR,
            calories: calories,
            proteinG: proteinG,
            carbsG: carbsG,
            fatG: fatG,
            waterMl: waterMl,
            coachNoteTR: baseNote + waterNote
        )
    }

    public static func weeklyCoachCheckIn(
        sessions: [WorkoutSession],
        measurements: [BodyMeasurement],
        catalog: CatalogRepository = .shared,
        now: Date = Date()
    ) -> WeeklyCoachReport {
        let weekAgo = now.addingTimeInterval(-7 * 86_400)
        let twoWeeksAgo = now.addingTimeInterval(-14 * 86_400)

        let recentSessions = sessions.filter { s in
            guard let end = s.endedAt else { return false }
            return end >= weekAgo && end <= now
        }
        let activeDays7d = Set(recentSessions.map { Calendar.current.startOfDay(for: $0.startedAt) }).count
        let workingSets7d = recentSessions.reduce(0) { total, session in
            total + session.exercises.reduce(0) { exSum, exLog in
                exSum + exLog.sets.filter { $0.completed && $0.type != .warmup }.count
            }
        }

        let volume = MuscleVolumeEngine.weeklyMuscleVolume(sessions: sessions, referenceDate: now, days: 7, catalog: catalog)
        let laggingMusclesTR = majorMuscles
            .filter { (volume[$0]?.sets ?? 0) < 6.0 }
            .sorted { (volume[$0]?.sets ?? 0) < (volume[$1]?.sets ?? 0) }
            .prefix(3)
            .compactMap { MuscleCatalog.labelsTR[$0] }

        let rolling = TrainingAnalyticsEngine.rollingWeightAverage(measurements: measurements, window: 7)
            .filter { $0.date >= twoWeeksAgo && $0.date <= now }

        var weeklyWeightDeltaKg: Double?
        if let first = rolling.first, let last = rolling.last,
           last.date.timeIntervalSince(first.date) >= 4 * 86_400 {
            let daysSpan = max(4.0, last.date.timeIntervalSince(first.date) / 86_400.0)
            let rawDelta = (last.rollingAvgKg - first.rollingAvgKg) * (7.0 / daysSpan)
            weeklyWeightDeltaKg = (rawDelta * 100).rounded() / 100
        }

        var calorieAdjustmentKcal = 0
        let headlineTR: String
        var actions: [String] = []

        if let delta = weeklyWeightDeltaKg {
            if delta > 0.15 {
                calorieAdjustmentKcal = -150
                headlineTR = "Haftalık Kilo Artışı (+\(String(format: "%.2f", delta)) kg)"
                actions.append("Rekompozisyon için günlük kaloriyi -150 kcal azalt, proteini sabit tut.")
            } else if delta < -0.7 {
                calorieAdjustmentKcal = 100
                headlineTR = "Hızlı Kilo Düşüşü (\(String(format: "%.2f", delta)) kg)"
                actions.append("Kas kaybını önlemek için günlük kaloriyi +100 kcal artır.")
            } else {
                headlineTR = "İdeal Rekompozisyon Hızı (\(String(format: "%+.2f", delta)) kg/hf)"
                actions.append("Kalori hedefin yerinde; ağırlıklarda çift progresyona devam et.")
            }
        } else if activeDays7d >= 3 {
            headlineTR = "Haftalık Düzen Güçlü (\(activeDays7d) Gün)"
            actions.append("Daha net kalori ayarı için haftada en az 2 kez tartı ölçümü ekle.")
        } else {
            headlineTR = "Haftalık Hacim Geliştirilebilir (\(activeDays7d) Gün)"
            actions.append("Bu hafta en az 3 kuvvet seansı ve 2 tartı ölçümü hedefle.")
        }

        if !laggingMusclesTR.isEmpty {
            actions.append("Eksik hacim: \(laggingMusclesTR.joined(separator: ", ")). Sıradaki seansta öncelik ver.")
        }

        return WeeklyCoachReport(
            activeDays7d: activeDays7d,
            workingSets7d: workingSets7d,
            weeklyWeightDeltaKg: weeklyWeightDeltaKg,
            calorieAdjustmentKcal: calorieAdjustmentKcal,
            laggingMusclesTR: laggingMusclesTR,
            headlineTR: headlineTR,
            actionNoteTR: actions.joined(separator: " ")
        )
    }
}
