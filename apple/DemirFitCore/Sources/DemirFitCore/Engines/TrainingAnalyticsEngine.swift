import Foundation

public struct MuscleBalanceReport: Sendable, Codable, Equatable {
    public let pushSets: Double
    public let pullSets: Double
    public let pushPullRatio: Double
    public let pushPullStatusTR: String
    public let quadSets: Double
    public let posteriorSets: Double
    public let quadPosteriorRatio: Double
    public let legStatusTR: String
    public let coachSummaryTR: String
}

public struct SessionTonnagePoint: Identifiable, Sendable, Codable, Equatable {
    public let id: String
    public let date: Date
    public let name: String
    public let tonnageKg: Double
    public let workingSets: Int
}

public struct RollingWeightPoint: Identifiable, Sendable, Codable, Equatable {
    public let id: String
    public let date: Date
    public let weightKg: Double
    public let rollingAvgKg: Double
}

public enum TrainingAnalyticsEngine {
    private static func round1(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }

    private static func round2(_ value: Double) -> Double {
        (value * 100).rounded() / 100
    }

    public static func muscleBalance(from volume: [String: MuscleVolumeRecord]) -> MuscleBalanceReport {
        func sets(_ id: String) -> Double { volume[id]?.sets ?? 0 }

        let pushSets = round1(sets("chest") + sets("upper_chest") + sets("front_delts") + sets("triceps"))
        let pullSets = round1(sets("lats") + sets("upper_back") + sets("rear_delts") + sets("biceps"))
        let pushPullRatio = pullSets == 0 ? (pushSets > 0 ? 9.9 : 1.0) : round1(pushSets / pullSets)

        let pushPullStatusTR: String
        if pushSets + pullSets < 4 {
            pushPullStatusTR = "Veri Az"
        } else if pushPullRatio > 1.25 {
            pushPullStatusTR = "İtiş Baskın"
        } else if pushPullRatio < 0.8 {
            pushPullStatusTR = "Çekiş Baskın"
        } else {
            pushPullStatusTR = "Dengeli"
        }

        let quadSets = round1(sets("quads"))
        let posteriorSets = round1(sets("hamstrings") + sets("glutes"))
        let quadPosteriorRatio = posteriorSets == 0 ? (quadSets > 0 ? 9.9 : 1.0) : round1(quadSets / posteriorSets)

        let legStatusTR: String
        if quadSets + posteriorSets < 3 {
            legStatusTR = "Veri Az"
        } else if quadPosteriorRatio > 1.3 {
            legStatusTR = "Ön Bacak Baskın"
        } else if quadPosteriorRatio < 0.7 {
            legStatusTR = "Arka Zincir Baskın"
        } else {
            legStatusTR = "Dengeli"
        }

        var parts: [String] = []
        switch pushPullStatusTR {
        case "İtiş Baskın":
            parts.append("İtiş hacmi çekişten yüksek — sırt ve arka omuz seti eklemek omuz sağlığını korur.")
        case "Çekiş Baskın":
            parts.append("Çekiş hacmi yüksek — göğüs/omuz itiş dengesini gözden geçir.")
        case "Dengeli":
            parts.append("İtiş / çekiş dengesi ideal aralıkta.")
        default:
            break
        }

        switch legStatusTR {
        case "Ön Bacak Baskın":
            parts.append("Arka bacak ve kalça hacmini biraz artırman önerilir.")
        case "Arka Zincir Baskın":
            parts.append("Ön bacak (quads) için ekstra set eklenebilir.")
        case "Dengeli":
            parts.append("Alt vücut ön / arka zincir oranı dengeli.")
        default:
            break
        }

        let summary = parts.isEmpty
            ? "Daha net denge analizi için haftada en az 2 antrenman kaydet."
            : parts.joined(separator: " ")

        return MuscleBalanceReport(
            pushSets: pushSets,
            pullSets: pullSets,
            pushPullRatio: pushPullRatio,
            pushPullStatusTR: pushPullStatusTR,
            quadSets: quadSets,
            posteriorSets: posteriorSets,
            quadPosteriorRatio: quadPosteriorRatio,
            legStatusTR: legStatusTR,
            coachSummaryTR: summary
        )
    }

    public static func tonnageSeries(sessions: [WorkoutSession], limit: Int = 8) -> [SessionTonnagePoint] {
        let finished = sessions
            .filter { $0.endedAt != nil }
            .sorted { $0.startedAt < $1.startedAt }
        let slice = finished.suffix(limit)
        return slice.map { s in
            let working = s.exercises.reduce(0) { sum, ex in
                sum + ex.sets.filter { $0.completed && $0.type != .warmup }.count
            }
            return SessionTonnagePoint(
                id: s.id,
                date: s.startedAt,
                name: s.name,
                tonnageKg: s.totalTonnageKg.rounded(),
                workingSets: working
            )
        }
    }

    public static func rollingWeightAverage(measurements: [BodyMeasurement], window: Int = 7) -> [RollingWeightPoint] {
        let sorted = measurements.sorted { $0.date < $1.date }
        let safeWindow = max(1, window)
        return sorted.enumerated().map { idx, m in
            let start = max(0, idx - safeWindow + 1)
            let slice = sorted[start...idx]
            let avg = slice.reduce(0.0) { $0 + $1.weightKg } / Double(slice.count)
            return RollingWeightPoint(
                id: m.id,
                date: m.date,
                weightKg: m.weightKg,
                rollingAvgKg: round2(avg)
            )
        }
    }
}
