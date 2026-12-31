import Foundation

public enum TrainingGoal: String, Codable, Sendable, CaseIterable {
    case hypertrophy
    case fatLoss = "fat_loss"
    case strength
    case conditioning

    public var labelTR: String {
        switch self {
        case .hypertrophy: return "Kas Gelişimi (Hipertrofi)"
        case .fatLoss: return "Yağ Yakımı & Sıkılaşma"
        case .strength: return "Güç & Kuvvet"
        case .conditioning: return "Kondisyon & Sağlık"
        }
    }
}

public enum ProgramGeneratorEngine {
    private static let weekdaysTR = ["Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi", "Pazar"]

    /// Generates a 100% equipment-compatible training program for any analyzed gym facility.
    public static func generateProgram(
        for gym: GymFacility,
        daysPerWeek: Int = 4,
        goal: TrainingGoal = .hypertrophy,
        includeCardio: Bool = true,
        jointGuards: Set<JointGuard> = [],
        catalog: CatalogRepository = .shared
    ) -> Program {
        let clampedDays = max(2, min(6, daysPerWeek))
        let availableEq = Set(gym.availableEquipmentIds)
        let closed = Set(gym.closedDays)
        let openDays = weekdaysTR.filter { !closed.contains($0) }
        let schedulePool = openDays.count >= clampedDays ? openDays : weekdaysTR

        func pick(_ candidates: [String], used: inout Set<String>) -> String? {
            if !jointGuards.isEmpty {
                for id in candidates where !used.contains(id) {
                    if let ex = catalog.exerciseById[id],
                       availableEq.contains(ex.equipmentId),
                       JointGuardEngine.isJointSafe(ex, activeGuards: jointGuards) {
                        used.insert(id)
                        return id
                    }
                }
            }
            for id in candidates where !used.contains(id) {
                if let ex = catalog.exerciseById[id], availableEq.contains(ex.equipmentId) {
                    used.insert(id)
                    return id
                }
            }
            return nil
        }

        let dayTemplates: [(name: String, focus: String, warmupId: String, cooldownId: String, slots: [[String]])]
        if clampedDays <= 3 {
            dayTemplates = Array([
                ("Tüm Vücut A", "Bacak, Göğüs, Sırt, Omuz, Core", "full_body", "full_stretch", [
                    ["barbell-back-squat", "smith-machine-squat", "leg-press-45", "goblet-squat"],
                    ["barbell-bench-press", "chest-press-machine", "incline-dumbbell-press", "dumbbell-floor-press"],
                    ["lat-pulldown", "pull-up", "seated-cable-row", "one-arm-dumbbell-row"],
                    ["shoulder-press-machine", "seated-dumbbell-shoulder-press", "dumbbell-lateral-raise"],
                    ["decline-weighted-crunch", "cable-crunch", "plank"]
                ]),
                ("Tüm Vücut B", "Arka Zincir, Üst Göğüs, Kürek, Kol", "full_body", "full_stretch", [
                    ["romanian-deadlift", "back-extension-45", "seated-leg-curl"],
                    ["incline-dumbbell-press", "smith-incline-press", "pec-deck-fly", "dumbbell-floor-press"],
                    ["seated-cable-row", "chest-supported-row-machine", "one-arm-dumbbell-row"],
                    ["cable-face-pull", "dumbbell-lateral-raise"],
                    ["dumbbell-hammer-curl", "ez-bar-curl", "preacher-curl-machine"]
                ]),
                ("Tüm Vücut C", "Denge, Kalça, Bel & Core", "full_body", "full_stretch", [
                    ["leg-press-45", "smith-machine-squat", "goblet-squat"],
                    ["chest-press-machine", "pec-deck-fly", "dumbbell-floor-press"],
                    ["chest-supported-row-machine", "lat-pulldown", "one-arm-dumbbell-row"],
                    ["back-extension-45", "romanian-deadlift", "dead-bug"],
                    ["plank", "decline-weighted-crunch", "cable-crunch"]
                ])
            ].prefix(clampedDays))
        } else {
            let base: [(name: String, focus: String, warmupId: String, cooldownId: String, slots: [[String]])] = [
                ("Üst Vücut A", "Göğüs, Sırt, Omuz, Triceps", "upper_push", "upper_stretch", [
                    ["barbell-bench-press", "chest-press-machine", "smith-incline-press", "dumbbell-floor-press"],
                    ["lat-pulldown", "pull-up", "one-arm-dumbbell-row"],
                    ["shoulder-press-machine", "seated-dumbbell-shoulder-press"],
                    ["seated-cable-row", "chest-supported-row-machine", "one-arm-dumbbell-row"],
                    ["triceps-rope-pushdown", "triceps-overhead-extension", "dumbbell-floor-press"]
                ]),
                ("Alt Vücut A", "Ön/Arka Bacak, Karın", "lower_body", "lower_stretch", [
                    ["barbell-back-squat", "smith-machine-squat", "leg-press-45", "goblet-squat"],
                    ["seated-leg-curl", "back-extension-45", "romanian-deadlift"],
                    ["leg-extension", "dumbbell-bulgarian-split-squat", "goblet-squat"],
                    ["decline-weighted-crunch", "cable-crunch", "plank"]
                ]),
                ("Üst Vücut B", "Üst Göğüs, Sırt, Omuz, Biceps", "upper_pull", "upper_stretch", [
                    ["incline-dumbbell-press", "smith-incline-press", "chest-press-machine"],
                    ["seated-cable-row", "chest-supported-row-machine", "one-arm-dumbbell-row"],
                    ["pec-deck-fly", "dumbbell-floor-press"],
                    ["cable-face-pull", "dumbbell-lateral-raise"],
                    ["preacher-curl-machine", "ez-bar-curl", "dumbbell-hammer-curl"]
                ]),
                ("Alt Vücut B", "Arka Zincir, Kalça, Bel & Core", "lower_body", "lower_stretch", [
                    ["romanian-deadlift", "back-extension-45", "hip-thrust"],
                    ["leg-press-45", "smith-machine-squat", "goblet-squat"],
                    ["back-extension-45", "seated-leg-curl", "dead-bug"],
                    ["plank", "decline-weighted-crunch", "cable-crunch"]
                ])
            ]
            dayTemplates = Array((base + base).prefix(clampedDays))
        }

        let targetReps = goal == .strength ? "5-7" : goal == .fatLoss ? "10-12" : "8-12"
        let restSec = goal == .strength ? 150 : goal == .fatLoss ? 75 : 105

        let days: [ProgramDay] = dayTemplates.enumerated().map { idx, tpl in
            var used = Set<String>()
            var entries: [ProgramExercise] = tpl.slots.compactMap { candidates in
                guard let exId = pick(candidates, used: &used) else { return nil }
                return ProgramExercise(
                    exerciseId: exId,
                    targetSets: 3,
                    targetReps: targetReps,
                    targetRpe: 8.5,
                    restSeconds: restSec,
                    supersetGroup: nil,
                    note: nil
                )
            }
            if includeCardio, let cardioId = pick(["incline-treadmill-walk", "interval-bike-elliptical"], used: &used) {
                entries.append(ProgramExercise(
                    exerciseId: cardioId,
                    targetSets: 1,
                    targetReps: goal == .fatLoss ? "18 dk" : "12 dk",
                    targetRpe: 7.0,
                    restSeconds: 30,
                    supersetGroup: nil,
                    note: "Bölge 2 nabız bandı."
                ))
            }
            let weekday = schedulePool[idx % schedulePool.count]
            return ProgramDay(
                id: "gen-\(gym.id)-d\(idx + 1)",
                name: "\(weekday) · \(tpl.name)",
                focus: tpl.focus,
                warmupId: tpl.warmupId,
                cooldownId: tpl.cooldownId,
                estimatedMinutes: includeCardio ? 65 : 55,
                exercises: entries
            )
        }

        return Program(
            id: "generated-\(gym.id)-\(clampedDays)d",
            name: "\(gym.name) — \(clampedDays) Günlük Plan",
            subtitle: "\(goal.labelTR) · %100 salon ekipman uyumlu",
            level: "Orta",
            daysPerWeek: clampedDays,
            equipmentHint: "\(gym.availableEquipmentIds.count) aktif alet",
            days: days
        )
    }
}
