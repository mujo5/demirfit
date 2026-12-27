import Foundation

public struct BloodPressureLog: Identifiable, Codable, Sendable, Equatable {
    public var id: String
    public var date: Date
    public var systolic: Int
    public var diastolic: Int
    public var pulseBpm: Int?
    public var source: String

    public init(
        id: String = UUID().uuidString,
        date: Date = Date(),
        systolic: Int,
        diastolic: Int,
        pulseBpm: Int? = nil,
        source: String = "manual_cuff"
    ) {
        self.id = id
        self.date = date
        self.systolic = systolic
        self.diastolic = diastolic
        self.pulseBpm = pulseBpm
        self.source = source
    }
}

public struct BloodPressureAssessment: Sendable, Codable, Equatable {
    public let categoryTR: String
    public let severity: String
    public let avoidValsalva: Bool
    public let preferZone2: Bool
    public let pauseIntenseTraining: Bool
    public let guidanceTR: String
}

public struct CardioHealthSummary: Sendable, Codable, Equatable {
    public let hrrLabelTR: String
    public let vo2LabelTR: String
    public let summaryTR: String
}

public struct StressDeviationSignal: Sendable, Codable, Equatable {
    public let level: String // "normal" | "caution" | "alert"
    public let flaggedSignals: [String]
    public let titleTR: String
    public let adviceTR: String
}

public struct BreathingPhase: Sendable, Codable, Equatable {
    public let labelTR: String
    public let remainingInPhase: Int
    public let phaseDuration: Int
    public let cycleNumber: Int
}

public enum HealthSafetyEngine {
    /// Tıbbi tanı değildir; üst kol manşonlu tansiyon ölçümünü güvenli egzersiz rehberine çevirir.
    public static func evaluateBloodPressure(systolic: Int, diastolic: Int) -> BloodPressureAssessment {
        if systolic >= 180 || diastolic >= 120 {
            return BloodPressureAssessment(
                categoryTR: "Çok Yüksek — Antrenmanı Ertele",
                severity: "critical",
                avoidValsalva: true,
                preferZone2: true,
                pauseIntenseTraining: true,
                guidanceTR: "Bugün ağır antrenmanı ertele, dinlenip ölçümü tekrarla. Belirti varsa tıbbi destek al."
            )
        }
        if systolic >= 140 || diastolic >= 90 {
            return BloodPressureAssessment(
                categoryTR: "Yüksek (Dikkat)",
                severity: "high",
                avoidValsalva: true,
                preferZone2: true,
                pauseIntenseTraining: false,
                guidanceTR: "Nefesi kilitleme (Valsalva yok). Bölge 2 yürüyüş/eliptik ve RPE ≤ 7.5 tercih et. Sauna önerilmez."
            )
        }
        if systolic >= 130 || diastolic >= 80 {
            return BloodPressureAssessment(
                categoryTR: "Yükselmiş",
                severity: "elevated",
                avoidValsalva: true,
                preferZone2: false,
                pauseIntenseTraining: false,
                guidanceTR: "Kaldırırken düzenli nefes ver, RPE ≤ 8 koru ve bitişte 2 dk 4-4-6 nefes yap."
            )
        }
        if systolic >= 120 && diastolic < 80 {
            return BloodPressureAssessment(
                categoryTR: "Yüksek-Normal",
                severity: "normal_high",
                avoidValsalva: false,
                preferZone2: false,
                pauseIntenseTraining: false,
                guidanceTR: "Normal antrenman yapılabilir; Bölge 2 aerobik seans uzun vadeli dengeyi destekler."
            )
        }
        return BloodPressureAssessment(
            categoryTR: "Normal",
            severity: "normal",
            avoidValsalva: false,
            preferZone2: false,
            pauseIntenseTraining: false,
            guidanceTR: "Egzersiz için uygun aralıkta. Kontrollü nefesle devam edebilirsin."
        )
    }

    public static func evaluateCardioHealth(vo2Max: Double?, hrr1MinBpm: Int?) -> CardioHealthSummary {
        let hrrLabel: String
        if let hrr = hrr1MinBpm {
            if hrr >= 30 { hrrLabel = "Mükemmel" }
            else if hrr >= 20 { hrrLabel = "İyi" }
            else if hrr >= 12 { hrrLabel = "Geliştirilebilir" }
            else { hrrLabel = "Düşük Toparlanma" }
        } else {
            hrrLabel = "Veri Yok"
        }

        let vo2Label: String
        if let vo2 = vo2Max {
            if vo2 >= 48 { vo2Label = "Üstün" }
            else if vo2 >= 41 { vo2Label = "İyi" }
            else if vo2 >= 34 { vo2Label = "Orta" }
            else { vo2Label = "Geliştirilebilir" }
        } else {
            vo2Label = "Veri Yok"
        }

        var parts: [String] = []
        if let hrr = hrr1MinBpm { parts.append("1 dk nabız düşüşü: \(hrr) BPM (\(hrrLabel)).") }
        if let vo2 = vo2Max { parts.append("VO₂max: \(String(format: "%.1f", vo2)) (\(vo2Label)).") }
        if parts.isEmpty { parts.append("Apple Watch SE yürüyüş/koşu sonrası VO₂max ve HRR verisi eklenebilir.") }

        return CardioHealthSummary(hrrLabelTR: hrrLabel, vo2LabelTR: vo2Label, summaryTR: parts.joined(separator: " "))
    }

    public static func detectStressSignal(input: SEReadinessInput) -> StressDeviationSignal {
        let baseHrv = max(15.0, input.baselineHrvMs)
        let hrvDeltaPct = ((input.hrvMs - baseHrv) / baseHrv) * 100.0
        let rhrDelta = input.restingHrBpm - input.baselineRhrBpm

        var flagged: [String] = []
        if rhrDelta >= 5.0 { flagged.append("Dinlenme nabzı +\(Int(rhrDelta.rounded())) BPM") }
        if hrvDeltaPct <= -20.0 { flagged.append("HRV %\(Int(hrvDeltaPct.rounded()))") }
        if input.sleepHours < 5.5 { flagged.append("Uyku \(String(format: "%.1f", input.sleepHours)) sa") }

        if flagged.count >= 2 {
            return StressDeviationSignal(
                level: "alert",
                flaggedSignals: flagged,
                titleTR: "Vücut Stres Altında (Dinlenme Önerilir)",
                adviceTR: "\(flagged.joined(separator: ", ")). Aşırı yüklenme/yorgunluk işareti olabilir (tıbbi tanı değildir)."
            )
        }
        if flagged.count == 1 {
            return StressDeviationSignal(
                level: "caution",
                flaggedSignals: flagged,
                titleTR: "Tek Sinyal Sapması (Dikkat)",
                adviceTR: "\(flagged[0]). Bugün hacmi hafif tutup uyku ve hidrasyona odaklan."
            )
        }
        return StressDeviationSignal(
            level: "normal",
            flaggedSignals: [],
            titleTR: "Dengeli Sağlık Trendi",
            adviceTR: "HRV, dinlenme nabzı ve uyku bazal aralığında."
        )
    }

    public static func estimateHydrationMl(durationMinutes: Int, avgHrBpm: Int = 132, saunaMinutes: Int = 0) -> Int {
        let safeMin = Double(max(0, durationMinutes))
        let safeSauna = Double(max(0, saunaMinutes))
        let hrFactor = avgHrBpm >= 150 ? 1.25 : (avgHrBpm >= 135 ? 1.05 : 0.9)
        let raw = safeMin * 10.0 * hrFactor + safeSauna * 25.0
        return max(250, Int((raw / 250.0).rounded()) * 250)
    }

    public static func breathingPhase(elapsedSeconds: Int) -> BreathingPhase {
        let safe = max(0, elapsedSeconds)
        let pos = safe % 14
        let cycle = (safe / 14) + 1
        if pos < 4 {
            return BreathingPhase(labelTR: "Nefes Al", remainingInPhase: 4 - pos, phaseDuration: 4, cycleNumber: cycle)
        }
        if pos < 8 {
            return BreathingPhase(labelTR: "Tut", remainingInPhase: 4 - (pos - 4), phaseDuration: 4, cycleNumber: cycle)
        }
        return BreathingPhase(labelTR: "Yavaşça Ver", remainingInPhase: 6 - (pos - 8), phaseDuration: 6, cycleNumber: cycle)
    }
}
