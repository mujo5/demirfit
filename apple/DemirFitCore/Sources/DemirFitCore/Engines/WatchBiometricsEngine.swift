import Foundation

public struct RestReadinessResult: Sendable, Equatable {
    public let dropBpm: Int
    public let currentZone: Int
    public let isReady: Bool
    public let messageTR: String
    public let suggestedExtraSeconds: Int
}

public struct SaunaSafetyResult: Sendable, Equatable {
    public let isWarning: Bool
    public let isCritical: Bool
    public let messageTR: String
}

public struct SwimLapSummary: Sendable, Equatable {
    public let laps: Int
    public let meters: Int
    public let pacePer100mSec: Int?
    public let swolfScore: Int?
    public let efficiencyTR: String?

    public init(
        laps: Int,
        meters: Int,
        pacePer100mSec: Int?,
        swolfScore: Int? = nil,
        efficiencyTR: String? = nil
    ) {
        self.laps = laps
        self.meters = meters
        self.pacePer100mSec = pacePer100mSec
        self.swolfScore = swolfScore
        self.efficiencyTR = efficiencyTR
    }
}

public enum RestHapticCue: String, Sendable, Equatable {
    case none
    case tenSecondsLeft
    case restFinished
    case hrHighExtend
    case readyEarly
}

public enum WatchBiometricsEngine {
    /// Karvonen Heart Rate Reserve (HRR) 5-zone calculation.
    public static func zone(for bpm: Int, age: Int = 29, restingHr: Int = 60) -> Int {
        let maxHr = max(140, 220 - max(14, age))
        let hrr = max(1, maxHr - restingHr)
        let pct = Double(max(0, bpm - restingHr)) / Double(hrr)
        switch pct {
        case ..<0.60: return 1
        case 0.60..<0.70: return 2
        case 0.70..<0.80: return 3
        case 0.80..<0.90: return 4
        default: return 5
        }
    }

    /// Evaluates Heart Rate Recovery (HRR) readiness during inter-set rest.
    public static func evaluateRestReadiness(
        peakHr: Int,
        currentHr: Int,
        elapsedRestSec: Int,
        targetRestSec: Int,
        age: Int = 29,
        restingHr: Int = 60
    ) -> RestReadinessResult {
        let drop = max(0, peakHr - currentHr)
        let curZone = zone(for: currentHr, age: age, restingHr: restingHr)

        if curZone >= 4 {
            return RestReadinessResult(
                dropBpm: drop,
                currentZone: curZone,
                isReady: false,
                messageTR: "Nabız yüksek (Bölge \(curZone)) · +20 sn daha dinlen",
                suggestedExtraSeconds: 20
            )
        }

        if (elapsedRestSec >= 45 && drop >= 22 && curZone <= 2) || (elapsedRestSec >= targetRestSec && curZone <= 2) {
            return RestReadinessResult(
                dropBpm: drop,
                currentZone: curZone,
                isReady: true,
                messageTR: "Toparlandın (-{\(drop)} BPM) · Yeni sete hazırsın!".replacingOccurrences(of: "{", with: "").replacingOccurrences(of: "}", with: ""),
                suggestedExtraSeconds: 0
            )
        }

        if elapsedRestSec >= targetRestSec {
            return RestReadinessResult(
                dropBpm: drop,
                currentZone: curZone,
                isReady: true,
                messageTR: "Süre doldu (Bölge \(curZone)) · İstersen başla",
                suggestedExtraSeconds: 0
            )
        }

        return RestReadinessResult(
            dropBpm: drop,
            currentZone: curZone,
            isReady: false,
            messageTR: "Dinleniyor · Toparlanma -\(drop) BPM",
            suggestedExtraSeconds: 0
        )
    }

    /// Banister-inspired TRIMP scaled to a clean 0–100 strain score.
    public static func strainScore(
        avgHr: Int,
        durationMinutes: Double,
        age: Int = 29,
        restingHr: Int = 60
    ) -> Int {
        let maxHr = max(140, 220 - max(14, age))
        let hrr = max(1, maxHr - restingHr)
        let ratio = max(0.0, min(1.0, Double(avgHr - restingHr) / Double(hrr)))
        let trimp = max(0, durationMinutes) * ratio * 0.64 * exp(1.92 * ratio)
        let scaled = Int((trimp * 0.85).rounded())
        return max(0, min(100, scaled))
    }

    /// Berlika Sauna / Hamam safety guardrails for heart rate and session duration.
    public static func evaluateSaunaSafety(currentHr: Int, elapsedMinutes: Double) -> SaunaSafetyResult {
        if currentHr >= 155 || elapsedMinutes >= 15.0 {
            return SaunaSafetyResult(
                isWarning: true,
                isCritical: true,
                messageTR: currentHr >= 155
                    ? "Nabız \(currentHr) BPM! Saunadan çıkıp serin duş al."
                    : "15 dk tamamlandı! Çıkıp su içmeyi unutma."
            )
        }
        if currentHr >= 140 || elapsedMinutes >= 12.0 {
            return SaunaSafetyResult(
                isWarning: true,
                isCritical: false,
                messageTR: "Dikkat: Nabız/süre yükseliyor, son 2–3 dk içinde bitir."
            )
        }
        return SaunaSafetyResult(
            isWarning: false,
            isCritical: false,
            messageTR: "Güvenli aralıkta · Derin nefesle rahatla"
        )
    }

    /// Computes real 25m pool laps, 100m pace, and SWOLF efficiency from HealthKit swimming data.
    public static func swimLapSummary(
        distanceMeters: Double,
        elapsedSeconds: Int,
        poolLengthMeters: Double = 25.0,
        strokeCount: Int? = nil
    ) -> SwimLapSummary {
        let meters = max(0, Int(distanceMeters.rounded()))
        let laps = poolLengthMeters > 0 ? Int((distanceMeters / poolLengthMeters).rounded(.down)) : 0
        let pace: Int? = distanceMeters >= 25 && elapsedSeconds > 0
            ? Int((Double(elapsedSeconds) / (distanceMeters / 100.0)).rounded())
            : nil

        var swolf: Int? = nil
        var eff: String? = nil
        if let strokes = strokeCount, strokes > 0, laps > 0, elapsedSeconds > 0 {
            let avgLapSec = Double(elapsedSeconds) / Double(laps)
            let avgStrokesPerLap = Double(strokes) / Double(laps)
            let val = Int((avgLapSec + avgStrokesPerLap).rounded())
            swolf = val
            eff = val <= 38 ? "Elit / Verimli" : (val <= 48 ? "İyi" : "Teknik Geliştirilebilir")
        }

        return SwimLapSummary(laps: laps, meters: meters, pacePer100mSec: pace, swolfScore: swolf, efficiencyTR: eff)
    }

    /// Distinguishable haptic pattern selector for screens-off Apple Watch SE usage.
    public static func restHapticCue(
        remainingSeconds: Int,
        readiness: RestReadinessResult?
    ) -> RestHapticCue {
        if remainingSeconds == 10 { return .tenSecondsLeft }
        if remainingSeconds <= 1 {
            if let r = readiness, r.currentZone >= 4 {
                return .hrHighExtend
            }
            return .restFinished
        }
        if let r = readiness, r.isReady, remainingSeconds > 15 {
            return .readyEarly
        }
        return .none
    }

    /// Apple Watch SE battery saver: only keep 50 Hz CoreMotion running during active strength sets.
    public static func seBatteryMotionActive(mode: WatchWorkoutMode, isResting: Bool) -> Bool {
        mode == .strength && !isResting
    }
}
