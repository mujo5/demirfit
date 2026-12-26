import Foundation

public enum OverloadActionType: String, Sendable {
    case weightUp = "weight_up"
    case repsUp = "reps_up"
    case maintain
    case deload
}

public struct OverloadSuggestion: Sendable, Equatable {
    public let type: OverloadActionType
    public let suggestedWeightKg: Double
    public let suggestedReps: Int
    public let previousWeightKg: Double
    public let previousReps: Int
    public let previous1RM: Double
    public let reasonTR: String
}

public struct PlateAllocation: Sendable, Equatable {
    public let plateKg: Double
    public let countPerSide: Int

    public init(plateKg: Double, countPerSide: Int) {
        self.plateKg = plateKg
        self.countPerSide = countPerSide
    }
}

public struct BarbellPlateBreakdown: Sendable, Equatable {
    public let targetKg: Double
    public let barKg: Double
    public let perSideKg: Double
    public let plates: [PlateAllocation]
    public let remainderKg: Double
}

public enum ProgressiveOverloadEngine {
    public static let standardPlatesKg: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25]

    /// Epley formula: weight * (1 + reps / 30)
    public static func estimated1RM(weightKg: Double, reps: Int) -> Double {
        guard weightKg > 0, reps > 0 else { return 0 }
        if reps == 1 { return (weightKg * 10).rounded() / 10 }
        return ((weightKg * (1.0 + Double(reps) / 30.0)) * 10).rounded() / 10
    }

    public static func suggestNextTarget(
        for exercise: Exercise,
        history: [WorkoutSession]
    ) -> OverloadSuggestion? {
        let completed = history
            .filter { $0.endedAt != nil }
            .sorted { $0.startedAt > $1.startedAt }

        for session in completed {
            guard let log = session.exercises.first(where: { $0.exerciseId == exercise.id }) else { continue }
            let working = log.sets.filter { $0.completed && $0.type != .warmup && $0.reps > 0 }
            guard !working.isEmpty else { continue }

            let best = working.max { a, b in
                let scoreA = estimated1RM(weightKg: a.weight, reps: a.reps) > 0 ? estimated1RM(weightKg: a.weight, reps: a.reps) : Double(a.reps)
                let scoreB = estimated1RM(weightKg: b.weight, reps: b.reps) > 0 ? estimated1RM(weightKg: b.weight, reps: b.reps) : Double(b.reps)
                return scoreA < scoreB
            }!

            let (minReps, maxReps) = parseRepRange(log.targetReps.isEmpty ? exercise.defaultRepRange : log.targetReps)
            let step = best.weight >= 10 ? 2.5 : 1.25
            let prev1RM = estimated1RM(weightKg: best.weight, reps: best.reps)

            if best.weight == 0 {
                return OverloadSuggestion(
                    type: .repsUp,
                    suggestedWeightKg: 0,
                    suggestedReps: best.reps + 1,
                    previousWeightKg: 0,
                    previousReps: best.reps,
                    previous1RM: 0,
                    reasonTR: "Geçen seansta \(best.reps) tekrar yaptın; bugün +1 tekrar hedefle."
                )
            }

            if let rpe = best.rpe, rpe >= 9.5, best.reps < minReps {
                let reduced = max(0, ((best.weight * 0.925) / step).rounded() * step)
                return OverloadSuggestion(
                    type: .deload,
                    suggestedWeightKg: reduced,
                    suggestedReps: minReps,
                    previousWeightKg: best.weight,
                    previousReps: best.reps,
                    previous1RM: prev1RM,
                    reasonTR: "Son set çok zorladı (RPE \(rpe)). Form için \(reduced) kg × \(minReps) tekrar öneriliyor."
                )
            }

            if best.reps >= maxReps, (best.rpe == nil || best.rpe! <= 8.5) {
                let nextW = ((best.weight + step) / 1.25).rounded() * 1.25
                return OverloadSuggestion(
                    type: .weightUp,
                    suggestedWeightKg: nextW,
                    suggestedReps: minReps,
                    previousWeightKg: best.weight,
                    previousReps: best.reps,
                    previous1RM: prev1RM,
                    reasonTR: "Üst tekrar sınırı (\(maxReps)) kontrollü geçildi; +\(step) kg artış zamanı."
                )
            }

            if let rpe = best.rpe, rpe >= 9.0, best.reps >= maxReps {
                return OverloadSuggestion(
                    type: .maintain,
                    suggestedWeightKg: best.weight,
                    suggestedReps: best.reps,
                    previousWeightKg: best.weight,
                    previousReps: best.reps,
                    previous1RM: prev1RM,
                    reasonTR: "Üst tekrara yüksek eforla (RPE \(rpe)) ulaşıldı; aynı ağırlığı koru."
                )
            }

            return OverloadSuggestion(
                type: .repsUp,
                suggestedWeightKg: best.weight,
                suggestedReps: min(maxReps, best.reps + 1),
                previousWeightKg: best.weight,
                previousReps: best.reps,
                previous1RM: prev1RM,
                reasonTR: "\(best.weight) kg ile +1 tekrar hedefleyerek yüklemeyi sürdür."
            )
        }

        return nil
    }

    public static func calculateBarbellPlates(targetKg: Double, barKg: Double = 20.0) -> BarbellPlateBreakdown {
        guard targetKg > barKg else {
            return BarbellPlateBreakdown(targetKg: targetKg, barKg: barKg, perSideKg: 0, plates: [], remainderKg: 0)
        }
        let perSide = (targetKg - barKg) / 2.0
        var remaining = perSide
        var allocations: [PlateAllocation] = []

        for plate in standardPlatesKg {
            let count = Int(((remaining + 0.0001) / plate).rounded(.down))
            if count > 0 {
                allocations.append(PlateAllocation(plateKg: plate, countPerSide: count))
                remaining -= Double(count) * plate
            }
        }

        return BarbellPlateBreakdown(
            targetKg: targetKg,
            barKg: barKg,
            perSideKg: (perSide * 100).rounded() / 100,
            plates: allocations,
            remainderKg: (remaining * 2 * 100).rounded() / 100
        )
    }

    private static func parseRepRange(_ text: String) -> (Int, Int) {
        let pattern = try? NSRegularExpression(pattern: "\\d+")
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = pattern?.matches(in: text, range: range) ?? []
        let numbers = matches.compactMap { match -> Int? in
            guard let r = Range(match.range, in: text) else { return nil }
            return Int(text[r])
        }
        if numbers.isEmpty { return (8, 12) }
        if numbers.count == 1 { return (numbers[0], numbers[0]) }
        return (numbers[0], numbers[1])
    }
}
