import Foundation

public enum VolumeStatus: String, Sendable {
    case low = "Eksik"
    case maintenance = "Bakım"
    case optimal = "Optimal"
    case high = "Yüksek"
}

public struct MuscleVolumeRecord: Sendable, Equatable {
    public let muscleId: String
    public let sets: Double
    public let status: VolumeStatus
}

public struct PersonalRecord: Sendable, Equatable {
    public let exerciseId: String
    public let maxWeightKg: Double
    public let maxWeightReps: Int
    public let maxEstimated1RM: Double
    public let maxSetVolumeKg: Double
}

public enum MuscleVolumeEngine {
    public static func status(for sets: Double) -> VolumeStatus {
        if sets < 4 { return .low }
        if sets < 8 { return .maintenance }
        if sets <= 18 { return .optimal }
        return .high
    }

    /// Primary muscle counts as 1.0 set, secondary muscle counts as 0.5 set.
    public static func weeklyMuscleVolume(
        sessions: [WorkoutSession],
        referenceDate: Date = Date(),
        days: Int = 7,
        catalog: CatalogRepository = .shared
    ) -> [String: MuscleVolumeRecord] {
        let cutoff = referenceDate.addingTimeInterval(-Double(days) * 86_400)
        var totals: [String: Double] = Dictionary(uniqueKeysWithValues: MuscleCatalog.labelsTR.keys.map { ($0, 0.0) })

        for session in sessions where session.endedAt != nil && session.startedAt >= cutoff {
            for log in session.exercises {
                guard let exercise = catalog.exerciseById[log.exerciseId] else { continue }
                let workingSets = Double(log.sets.filter { $0.completed && $0.type != .warmup }.count)
                guard workingSets > 0 else { continue }

                for m in exercise.primaryMuscles {
                    totals[m, default: 0] += workingSets * 1.0
                }
                for m in exercise.secondaryMuscles {
                    totals[m, default: 0] += workingSets * 0.5
                }
            }
        }

        return totals.mapValues { value in
            let rounded = (value * 10).rounded() / 10
            return MuscleVolumeRecord(muscleId: "", sets: rounded, status: status(for: rounded))
        }.reduce(into: [:]) { acc, pair in
            acc[pair.key] = MuscleVolumeRecord(muscleId: pair.key, sets: pair.value.sets, status: pair.value.status)
        }
    }

    public static func personalRecords(sessions: [WorkoutSession]) -> [String: PersonalRecord] {
        var map: [String: PersonalRecord] = [:]

        for session in sessions where session.endedAt != nil {
            for log in session.exercises {
                for set in log.sets where set.completed && set.type != .warmup && set.reps > 0 {
                    let e1rm = ProgressiveOverloadEngine.estimated1RM(weightKg: set.weight, reps: set.reps)
                    let vol = set.weight * Double(set.reps)
                    if let existing = map[log.exerciseId] {
                        let newMaxW = set.weight > existing.maxWeightKg ? set.weight : existing.maxWeightKg
                        let newMaxWR = set.weight > existing.maxWeightKg
                            ? set.reps
                            : (set.weight == existing.maxWeightKg ? max(existing.maxWeightReps, set.reps) : existing.maxWeightReps)
                        map[log.exerciseId] = PersonalRecord(
                            exerciseId: log.exerciseId,
                            maxWeightKg: newMaxW,
                            maxWeightReps: newMaxWR,
                            maxEstimated1RM: max(existing.maxEstimated1RM, e1rm),
                            maxSetVolumeKg: max(existing.maxSetVolumeKg, vol)
                        )
                    } else {
                        map[log.exerciseId] = PersonalRecord(
                            exerciseId: log.exerciseId,
                            maxWeightKg: set.weight,
                            maxWeightReps: set.reps,
                            maxEstimated1RM: e1rm,
                            maxSetVolumeKg: vol
                        )
                    }
                }
            }
        }

        return map
    }
}
