import Foundation

public struct SEReadinessInput: Codable, Sendable, Equatable {
    public let hrvMs: Double
    public let restingHrBpm: Double
    public let sleepHours: Double
    public let baselineHrvMs: Double
    public let baselineRhrBpm: Double

    public init(
        hrvMs: Double,
        restingHrBpm: Double,
        sleepHours: Double,
        baselineHrvMs: Double = 50,
        baselineRhrBpm: Double = 60
    ) {
        self.hrvMs = hrvMs
        self.restingHrBpm = restingHrBpm
        self.sleepHours = sleepHours
        self.baselineHrvMs = baselineHrvMs
        self.baselineRhrBpm = baselineRhrBpm
    }
}

public struct SEReadinessReport: Codable, Sendable, Equatable {
    public let score: Int
    public let tierTR: String
    public let loadMultiplier: Double
    public let coachNoteTR: String
    public let hrvDeltaPct: Int
    public let rhrDeltaBpm: Double
}

public struct Zone2LockStatus: Sendable, Equatable {
    public let lowerBpm: Int
    public let upperBpm: Int
    public let inZone: Bool
    public let cueTR: String
    public let hapticHint: String
}

public struct SEBatteryEstimate: Sendable, Equatable {
    public let drainPercent: Int
    public let savedPercent: Int
}

public enum SEReadinessEngine {
    public static func calculateReadiness(input: SEReadinessInput, previousStrain: Int = 0) -> SEReadinessReport {
        let baseHrv = max(15.0, input.baselineHrvMs)
        let baseRhr = max(35.0, input.baselineRhrBpm)

        let hrvDeltaPct = Int((((input.hrvMs - baseHrv) / baseHrv) * 100.0).rounded())
        let rhrDeltaBpm = ((input.restingHrBpm - baseRhr) * 10.0).rounded() / 10.0

        let hrvScore = max(0.0, min(100.0, 72.0 + Double(hrvDeltaPct) * 1.1))
        let rhrScore = max(0.0, min(100.0, 76.0 - rhrDeltaBpm * 4.5))
        let sleepScore = input.sleepHours >= 7.5
            ? min(100.0, 88.0 + (input.sleepHours - 7.5) * 10.0)
            : max(15.0, (input.sleepHours / 7.5) * 88.0)
        let strainPenalty = max(0.0, min(18.0, Double(previousStrain - 50) * 0.35))

        let raw = hrvScore * 0.4 + rhrScore * 0.25 + sleepScore * 0.35 - strainPenalty
        let score = max(0, min(100, Int(raw.rounded())))

        if score >= 78 {
            return SEReadinessReport(
                score: score,
                tierTR: "Tam Yük",
                loadMultiplier: 1.0,
                coachNoteTR: "HRV, dinlenme nabzı ve uyku çok iyi. Bugün progresif yükleme veya PR için ideal gün.",
                hrvDeltaPct: hrvDeltaPct,
                rhrDeltaBpm: rhrDeltaBpm
            )
        }
        if score >= 55 {
            return SEReadinessReport(
                score: score,
                tierTR: "Kontrollü",
                loadMultiplier: 0.92,
                coachNoteTR: "Hazırlık orta düzeyde. RPE 8 bandını aşmadan teknik odaklı çalış.",
                hrvDeltaPct: hrvDeltaPct,
                rhrDeltaBpm: rhrDeltaBpm
            )
        }
        return SEReadinessReport(
            score: score,
            tierTR: "Aktif Toparlanma",
            loadMultiplier: 0.82,
            coachNoteTR: "Toparlanma sinyalleri düşük. %82 yük veya Berlika Bölge 2 / havuz önerilir.",
            hrvDeltaPct: hrvDeltaPct,
            rhrDeltaBpm: rhrDeltaBpm
        )
    }

    public static func evaluateZone2Lock(currentHr: Int, age: Int = 29, restingHr: Int = 60) -> Zone2LockStatus {
        let maxHr = max(140, 220 - max(14, age))
        let hrr = max(1, maxHr - restingHr)
        let lower = Int((Double(restingHr) + Double(hrr) * 0.60).rounded())
        let upper = Int((Double(restingHr) + Double(hrr) * 0.70).rounded())

        if currentHr < lower {
            return Zone2LockStatus(lowerBpm: lower, upperBpm: upper, inZone: false, cueTR: "Hızlan (↑)", hapticHint: "directionUp")
        }
        if currentHr > upper {
            return Zone2LockStatus(lowerBpm: lower, upperBpm: upper, inZone: false, cueTR: "Yavaşla (↓)", hapticHint: "retry")
        }
        return Zone2LockStatus(lowerBpm: lower, upperBpm: upper, inZone: true, cueTR: "Hedef Bölge 2 ✓", hapticHint: "none")
    }

    public static func estimateSEBatteryDrain(
        durationMinutes: Double,
        mode: WatchWorkoutMode,
        motionSleepEnabled: Bool
    ) -> SEBatteryEstimate {
        let mins = max(0.0, durationMinutes)
        let basePerHour: Double
        switch mode {
        case .berlikaSwim25m: basePerHour = 14.0
        case .cardioZone2: basePerHour = 12.0
        case .saunaRecovery: basePerHour = 10.0
        case .cooldownBreathing: basePerHour = 8.0
        case .strength: basePerHour = 13.0
        }
        let fullDrain = (mins / 60.0) * basePerHour
        let savings = (mode == .strength && motionSleepEnabled) ? (mins / 60.0) * 4.0 : 0.0
        return SEBatteryEstimate(
            drainPercent: max(0, Int((fullDrain - savings).rounded())),
            savedPercent: max(0, Int(savings.rounded()))
        )
    }
}
