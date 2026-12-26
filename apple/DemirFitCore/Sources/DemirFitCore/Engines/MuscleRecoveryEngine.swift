import Foundation

public struct MuscleRecoveryRecord: Sendable, Equatable {
    public let muscleId: String
    public let readinessPercent: Int
    public let hoursSinceTrained: Int?
    public let statusTR: String
}

public enum MuscleRecoveryEngine {
    private static let largeMuscles: Set<String> = [
        "quads", "hamstrings", "glutes", "lats", "chest", "upper_chest", "lower_back", "upper_back"
    ]

    public static func calculateRecovery(
        sessions: [WorkoutSession],
        now: Date = Date(),
        catalog: CatalogRepository = .shared
    ) -> [String: MuscleRecoveryRecord] {
        var fatigue: [String: Double] = Dictionary(uniqueKeysWithValues: MuscleCatalog.labelsTR.keys.map { ($0, 0.0) })
        var lastTrained: [String: Date] = [:]

        for session in sessions where session.endedAt != nil {
            let endDate = session.endedAt ?? session.startedAt
            let hoursAgo = max(0, now.timeIntervalSince(endDate) / 3600.0)
            if hoursAgo > 120 { continue }

            for exLog in session.exercises {
                guard let ex = catalog.exerciseById[exLog.exerciseId] else { continue }
                let working = exLog.sets.filter { $0.completed && $0.type != .warmup }
                guard !working.isEmpty else { continue }

                let avgRpe = working.reduce(0.0) { $0 + ($1.rpe ?? 8.0) } / Double(working.count)
                let rpeFactor = avgRpe >= 9.0 ? 1.25 : (avgRpe >= 8.0 ? 1.0 : 0.8)

                func apply(_ muscle: String, weight: Double) {
                    let baseHours = largeMuscles.contains(muscle) ? 60.0 : 36.0
                    let window = baseHours * (0.75 + min(0.7, Double(working.count) * 0.08)) * rpeFactor
                    let remain = max(0.0, 1.0 - hoursAgo / window)
                    fatigue[muscle, default: 0] += remain * weight * (Double(working.count) * 14.0)
                    if let prev = lastTrained[muscle] {
                        if endDate > prev { lastTrained[muscle] = endDate }
                    } else {
                        lastTrained[muscle] = endDate
                    }
                }

                ex.primaryMuscles.forEach { apply($0, weight: 1.0) }
                ex.secondaryMuscles.forEach { apply($0, weight: 0.5) }
            }
        }

        var out: [String: MuscleRecoveryRecord] = [:]
        for muscle in MuscleCatalog.labelsTR.keys {
            let pct = max(5, min(100, Int((100.0 - fatigue[muscle, default: 0]).rounded())))
            let hrs = lastTrained[muscle].map { Int((now.timeIntervalSince($0) / 3600.0).rounded()) }
            let status = pct >= 80 ? "Hazır" : (pct >= 50 ? "Toparlanıyor" : "Yorgun")
            out[muscle] = MuscleRecoveryRecord(muscleId: muscle, readinessPercent: pct, hoursSinceTrained: hrs, statusTR: status)
        }
        return out
    }
}
