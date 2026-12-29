import Foundation

public enum SwimPoolLength: String, Codable, CaseIterable, Identifiable, Sendable {
    case m20 = "20m"
    case m25 = "25m"
    case m33 = "33.3m"
    case m50 = "50m"
    case openWater = "open_water"

    public var id: String { rawValue }

    public var meters: Double {
        switch self {
        case .m20: return 20.0
        case .m25: return 25.0
        case .m33: return 33.33
        case .m50: return 50.0
        case .openWater: return 0.0
        }
    }

    public var labelTR: String {
        switch self {
        case .m20: return "20m Havuz"
        case .m25: return "25m Yarı Olimpik"
        case .m33: return "33.3m Havuz"
        case .m50: return "50m Olimpik"
        case .openWater: return "Açık Su"
        }
    }

    public var shortLabel: String {
        switch self {
        case .m20: return "20m"
        case .m25: return "25m"
        case .m33: return "33m"
        case .m50: return "50m"
        case .openWater: return "Açık Su"
        }
    }

    public static func from(meters: Double) -> SwimPoolLength {
        if meters <= 0 { return .openWater }
        if meters <= 22 { return .m20 }
        if meters <= 29 { return .m25 }
        if meters <= 40 { return .m33 }
        return .m50
    }
}

public enum SwimStroke: String, Codable, CaseIterable, Identifiable, Sendable {
    case freestyle
    case breaststroke
    case backstroke
    case butterfly
    case mixed

    public var id: String { rawValue }

    public var labelTR: String {
        switch self {
        case .freestyle: return "Serbest"
        case .breaststroke: return "Kurbağalama"
        case .backstroke: return "Sırtüstü"
        case .butterfly: return "Kelebek"
        case .mixed: return "Karışık"
        }
    }
}

public enum SwimGoal: String, Codable, CaseIterable, Identifiable, Sendable {
    case recovery
    case fatLossZone2
    case endurance
    case cssSpeed

    public var id: String { rawValue }

    public var labelTR: String {
        switch self {
        case .recovery: return "Aktif Toparlanma"
        case .fatLossZone2: return "Yağ Yakımı · B2"
        case .endurance: return "Dayanıklılık"
        case .cssSpeed: return "Hız · CSS Eşik"
        }
    }
}

public enum SwimLevel: String, Codable, CaseIterable, Identifiable, Sendable {
    case beginner
    case intermediate
    case advanced

    public var id: String { rawValue }

    public var labelTR: String {
        switch self {
        case .beginner: return "Başlangıç"
        case .intermediate: return "Orta"
        case .advanced: return "İleri"
        }
    }
}

public struct SwimCSSZones: Codable, Equatable, Sendable {
    public let cssPacePer100mSec: Int
    public let z1RecoverySec: Int
    public let z2AerobicSec: Int
    public let z3ThresholdSec: Int
    public let z4SprintSec: Int
    public let speedMetersPerSec: Double

    public init(
        cssPacePer100mSec: Int,
        z1RecoverySec: Int,
        z2AerobicSec: Int,
        z3ThresholdSec: Int,
        z4SprintSec: Int,
        speedMetersPerSec: Double
    ) {
        self.cssPacePer100mSec = cssPacePer100mSec
        self.z1RecoverySec = z1RecoverySec
        self.z2AerobicSec = z2AerobicSec
        self.z3ThresholdSec = z3ThresholdSec
        self.z4SprintSec = z4SprintSec
        self.speedMetersPerSec = speedMetersPerSec
    }
}

public struct SwimDrill: Identifiable, Hashable, Sendable {
    public let id: String
    public let nameTR: String
    public let focusTR: String
    public let cueTR: String
    public let commonMistakeTR: String

    public init(id: String, nameTR: String, focusTR: String, cueTR: String, commonMistakeTR: String) {
        self.id = id
        self.nameTR = nameTR
        self.focusTR = focusTR
        self.cueTR = cueTR
        self.commonMistakeTR = commonMistakeTR
    }
}

public struct SwimSetBlock: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let phaseTR: String
    public let repeats: Int
    public let distanceMeters: Int
    public let restSeconds: Int
    public let stroke: SwimStroke
    public let cueTR: String
    public let targetZoneTR: String

    public var totalMeters: Int { repeats * distanceMeters }

    public init(
        id: String = UUID().uuidString,
        phaseTR: String,
        repeats: Int,
        distanceMeters: Int,
        restSeconds: Int,
        stroke: SwimStroke,
        cueTR: String,
        targetZoneTR: String
    ) {
        self.id = id
        self.phaseTR = phaseTR
        self.repeats = repeats
        self.distanceMeters = distanceMeters
        self.restSeconds = restSeconds
        self.stroke = stroke
        self.cueTR = cueTR
        self.targetZoneTR = targetZoneTR
    }
}

public struct SwimWorkoutPlan: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let titleTR: String
    public let goal: SwimGoal
    public let level: SwimLevel
    public let poolLength: SwimPoolLength
    public let totalMeters: Int
    public let estimatedMinutes: Int
    public let blocks: [SwimSetBlock]
    public let hybridWarningTR: String?

    public init(
        id: String = UUID().uuidString,
        titleTR: String,
        goal: SwimGoal,
        level: SwimLevel,
        poolLength: SwimPoolLength,
        totalMeters: Int,
        estimatedMinutes: Int,
        blocks: [SwimSetBlock],
        hybridWarningTR: String? = nil
    ) {
        self.id = id
        self.titleTR = titleTR
        self.goal = goal
        self.level = level
        self.poolLength = poolLength
        self.totalMeters = totalMeters
        self.estimatedMinutes = estimatedMinutes
        self.blocks = blocks
        self.hybridWarningTR = hybridWarningTR
    }
}

public struct SwimMetricsDetail: Equatable, Sendable {
    public let laps: Int
    public let meters: Int
    public let movingPacePer100mSec: Int?
    public let swolfScore: Int?
    public let dpsMeters: Double?
    public let spm: Int?
    public let efficiencyTR: String

    public init(
        laps: Int,
        meters: Int,
        movingPacePer100mSec: Int?,
        swolfScore: Int?,
        dpsMeters: Double?,
        spm: Int?,
        efficiencyTR: String
    ) {
        self.laps = laps
        self.meters = meters
        self.movingPacePer100mSec = movingPacePer100mSec
        self.swolfScore = swolfScore
        self.dpsMeters = dpsMeters
        self.spm = spm
        self.efficiencyTR = efficiencyTR
    }
}

public struct SwimSessionLog: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var date: Date
    public var dateKey: String
    public var poolLength: SwimPoolLength
    public var stroke: SwimStroke
    public var distanceMeters: Int
    public var durationSeconds: Int
    public var restSeconds: Int
    public var strokeCount: Int?
    public var calories: Int
    public var avgHeartRate: Int?
    public var swolfScore: Int?
    public var dpsMeters: Double?
    public var pacePer100mSec: Int?
    public var source: String // "manual" | "timer" | "healthkit" | "watch"
    public var healthKitUUID: String?
    public var notes: String?

    public init(
        id: String = UUID().uuidString,
        date: Date = Date(),
        dateKey: String? = nil,
        poolLength: SwimPoolLength = .m25,
        stroke: SwimStroke = .freestyle,
        distanceMeters: Int,
        durationSeconds: Int,
        restSeconds: Int = 0,
        strokeCount: Int? = nil,
        calories: Int = 0,
        avgHeartRate: Int? = nil,
        swolfScore: Int? = nil,
        dpsMeters: Double? = nil,
        pacePer100mSec: Int? = nil,
        source: String = "manual",
        healthKitUUID: String? = nil,
        notes: String? = nil
    ) {
        self.id = id
        self.date = date
        if let dateKey {
            self.dateKey = dateKey
        } else {
            let fmt = DateFormatter()
            fmt.calendar = Calendar(identifier: .gregorian)
            fmt.locale = Locale(identifier: "en_US_POSIX")
            fmt.dateFormat = "yyyy-MM-dd"
            self.dateKey = fmt.string(from: date)
        }
        self.poolLength = poolLength
        self.stroke = stroke
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
        self.restSeconds = restSeconds
        self.strokeCount = strokeCount
        self.calories = calories
        self.avgHeartRate = avgHeartRate
        self.swolfScore = swolfScore
        self.dpsMeters = dpsMeters
        self.pacePer100mSec = pacePer100mSec
        self.source = source
        self.healthKitUUID = healthKitUUID
        self.notes = notes
    }
}

public enum SwimEngine {
    public static let drills: [SwimDrill] = [
        SwimDrill(
            id: "catch-up",
            nameTR: "Catch-Up (Yakalamalı)",
            focusTR: "Kulaç uzunluğu & kayma (DPS)",
            cueTR: "Çekişe başlamadan önce diğer elin öndeki eline hafifçe dokunsun.",
            commonMistakeTR: "Öndeki eli aşağı bastırıp başı fazla yukarı kaldırmak."
        ),
        SwimDrill(
            id: "fingertip-drag",
            nameTR: "Fingertip Drag (Parmak Ucu Sürükleme)",
            focusTR: "Yüksek dirsek & rahat omuz geri dönüşü",
            cueTR: "Kol geri dönerken parmak uçların su yüzeyini hafifçe çizsin.",
            commonMistakeTR: "Omzu sıkarak kolu düz ve gergin savurmak."
        ),
        SwimDrill(
            id: "6-kick-switch",
            nameTR: "6-Kick Switch (6 Ayak Vuruş Değişim)",
            focusTR: "Gövde rotasyonu & denge",
            cueTR: "Yan pozisyonda 6 küçük ayak vuruşu yap, sonra tek kulaçla diğer yana dön.",
            commonMistakeTR: "Kalça sabit kalıp sadece başı yana çevirmek."
        ),
        SwimDrill(
            id: "single-arm",
            nameTR: "Tek Kol Serbest",
            focusTR: "Su yakalama simetrisi",
            cueTR: "Bir kol önde sabit uzansın, diğer kolla tam çekiş ve rotasyon yap.",
            commonMistakeTR: "Nefes alırken karşı kola erken yüklenip dengeyi kaybetmek."
        ),
        SwimDrill(
            id: "sculling",
            nameTR: "Sculling (Ön Su Hissi)",
            focusTR: "Avuç içi açısı & tutuş gücü",
            cueTR: "Ön kollar su içinde 8 çizer gibi hafif içe-dışa hareketle gövdeyi önde tut.",
            commonMistakeTR: "Bileği aşırı büküp suyu geri itmeden aşağı bastırmak."
        ),
        SwimDrill(
            id: "bilateral-breath",
            nameTR: "Bilateral Nefes (3 Kulaçta 1)",
            focusTR: "Simetrik omuz yükü & ritim",
            cueTR: "Her 3 kulaçta bir sırayla sağa ve sola nefes al; bakış hep suya yakın kalsın.",
            commonMistakeTR: "Nefes için başı kaldırıp kalçanın dibe çökmesine izin vermek."
        ),
    ]

    public static func calculateCSS(time400mSec: Int, time200mSec: Int) -> SwimCSSZones {
        let safe400 = max(180, time400mSec)
        let safe200 = max(80, min(safe400 - 20, time200mSec))
        let delta = max(20, safe400 - safe200)
        let speed = 200.0 / Double(delta)
        let css = max(45, Int((100.0 / speed).rounded()))
        return SwimCSSZones(
            cssPacePer100mSec: css,
            z1RecoverySec: css + 18,
            z2AerobicSec: css + 8,
            z3ThresholdSec: css,
            z4SprintSec: max(40, css - 8),
            speedMetersPerSec: (speed * 100).rounded() / 100
        )
    }

    public static func analyzeSession(
        distanceMeters: Int,
        totalSeconds: Int,
        restSeconds: Int = 0,
        poolLength: SwimPoolLength = .m25,
        strokeCount: Int? = nil
    ) -> SwimMetricsDetail {
        let meters = max(0, distanceMeters)
        let movingSec = max(1, totalSeconds - max(0, restSeconds))
        let laps: Int = (poolLength == .openWater || poolLength.meters <= 0)
            ? 0
            : Int((Double(meters) / poolLength.meters).rounded(.down))

        let pace: Int? = meters > 0
            ? Int((Double(movingSec) / Double(meters) * 100.0).rounded())
            : nil

        var dps: Double? = nil
        var spm: Int? = nil
        var swolf: Int? = nil
        var eff = "Kayıtlı"

        if let strokes = strokeCount, strokes > 0, meters > 0 {
            dps = ((Double(meters) / Double(strokes)) * 100.0).rounded() / 100.0
            spm = Int((Double(strokes) / (Double(movingSec) / 60.0)).rounded())

            // Normalize SWOLF to standard 25m length equivalent for apples-to-apples tracking
            let equiv25Laps = max(1.0, Double(meters) / 25.0)
            let secPer25 = Double(movingSec) / equiv25Laps
            let strokesPer25 = Double(strokes) / equiv25Laps
            let val = Int((secPer25 + strokesPer25).rounded())
            swolf = val
            if val <= 36 { eff = "Elit Verim" }
            else if val <= 45 { eff = "Çok İyi" }
            else if val <= 56 { eff = "Orta" }
            else { eff = "Geliştirilebilir" }
        } else if let pace {
            if pace <= 105 { eff = "Hızlı Tempo" }
            else if pace <= 130 { eff = "Dengeli Tempo" }
            else { eff = "Toparlanma Temposu" }
        }

        return SwimMetricsDetail(
            laps: laps,
            meters: meters,
            movingPacePer100mSec: pace,
            swolfScore: swolf,
            dpsMeters: dps,
            spm: spm,
            efficiencyTR: eff
        )
    }

    public static func generatePlan(
        goal: SwimGoal,
        level: SwimLevel,
        poolLength: SwimPoolLength,
        durationMinutes: Int,
        recentUpperBodyFatigue: Bool = false
    ) -> SwimWorkoutPlan {
        let clampedMin = max(20, min(75, durationMinutes))
        let unitStep = poolLength == .m50 ? 50 : 25

        func snap(_ value: Int) -> Int {
            max(unitStep, (value / unitStep) * unitStep)
        }

        let levelMult: Double = level == .beginner ? 0.72 : (level == .intermediate ? 1.0 : 1.28)
        let targetTotal = snap(Int((Double(clampedMin) * 32.0 * levelMult).rounded()))

        let warmDist = snap(max(unitStep * 2, targetTotal / 6))
        let drillDist = snap(max(unitStep, 50))
        let drillReps = level == .beginner ? 2 : 4
        let coolDist = snap(max(unitStep * 2, targetTotal / 8))
        let mainBudget = max(unitStep * 4, targetTotal - warmDist - (drillDist * drillReps) - coolDist)

        let effectiveGoal: SwimGoal = (recentUpperBodyFatigue && goal == .cssSpeed) ? .recovery : goal
        let hybridWarning: String? = recentUpperBodyFatigue
            ? "Son 24 saatte yoğun üst vücut antrenmanın var. Omuz/sırt koruması için sprint ve kelebek yerine Kontrollü Bölge 2 / teknik önerildi."
            : nil

        let mainBlock: SwimSetBlock
        switch effectiveGoal {
        case .recovery:
            let repDist = snap(50)
            let reps = max(4, min(12, mainBudget / repDist))
            mainBlock = SwimSetBlock(
                phaseTR: "Ana Set",
                repeats: reps,
                distanceMeters: repDist,
                restSeconds: 20,
                stroke: .freestyle,
                cueTR: "Rahat ritim, uzun kayma ve her 3 kulaçta nefes.",
                targetZoneTR: "Bölge 1 (Toparlanma)"
            )
        case .fatLossZone2:
            let repDist = snap(poolLength == .m50 ? 100 : 100)
            let reps = max(4, min(14, mainBudget / repDist))
            mainBlock = SwimSetBlock(
                phaseTR: "Ana Set",
                repeats: reps,
                distanceMeters: repDist,
                restSeconds: 15,
                stroke: .freestyle,
                cueTR: "Konuşulabilir tempo, sabit kulaç sayısıyla aerobik yağ yakımı.",
                targetZoneTR: "Bölge 2 (Aerobik)"
            )
        case .endurance:
            let repDist = snap(level == .beginner ? 100 : 200)
            let reps = max(3, min(10, mainBudget / repDist))
            mainBlock = SwimSetBlock(
                phaseTR: "Ana Set",
                repeats: reps,
                distanceMeters: repDist,
                restSeconds: 20,
                stroke: .freestyle,
                cueTR: "Her tekrarın son 25m'sini sabit tempoda bitir.",
                targetZoneTR: "Bölge 2–3"
            )
        case .cssSpeed:
            let repDist = snap(100)
            let reps = max(4, min(12, mainBudget / repDist))
            mainBlock = SwimSetBlock(
                phaseTR: "Ana Set",
                repeats: reps,
                distanceMeters: repDist,
                restSeconds: 25,
                stroke: .freestyle,
                cueTR: "CSS eşik hızında negatif split (ilk yarı kontrollü, ikinci yarı güçlü).",
                targetZoneTR: "Bölge 3 (CSS Eşik)"
            )
        }

        let blocks: [SwimSetBlock] = [
            SwimSetBlock(
                phaseTR: "Isınma",
                repeats: 1,
                distanceMeters: warmDist,
                restSeconds: 20,
                stroke: .mixed,
                cueTR: "Rahat serbest ve sırtüstü ile omuzları aç.",
                targetZoneTR: "Bölge 1"
            ),
            SwimSetBlock(
                phaseTR: "Teknik Drill",
                repeats: drillReps,
                distanceMeters: drillDist,
                restSeconds: 15,
                stroke: .freestyle,
                cueTR: drills[effectiveGoal == .recovery ? 0 : 1].nameTR + ": " + drills[effectiveGoal == .recovery ? 0 : 1].cueTR,
                targetZoneTR: "Teknik"
            ),
            mainBlock,
            SwimSetBlock(
                phaseTR: "Soğuma",
                repeats: 1,
                distanceMeters: coolDist,
                restSeconds: 0,
                stroke: .backstroke,
                cueTR: "Çok hafif tempo, uzun nefes ve omuz gevşetme.",
                targetZoneTR: "Bölge 1"
            ),
        ]

        let totalMeters = blocks.reduce(0) { $0 + $1.totalMeters }
        let estimatedMinutes = max(15, Int((Double(totalMeters) / 30.0).rounded()))

        return SwimWorkoutPlan(
            titleTR: "\(effectiveGoal.labelTR) · \(totalMeters)m",
            goal: effectiveGoal,
            level: level,
            poolLength: poolLength,
            totalMeters: totalMeters,
            estimatedMinutes: estimatedMinutes,
            blocks: blocks,
            hybridWarningTR: hybridWarning
        )
    }

    public static func formatPace(_ secPer100m: Int?) -> String {
        guard let secPer100m, secPer100m > 0 else { return "—" }
        return String(format: "%d:%02d /100m", secPer100m / 60, secPer100m % 60)
    }
}
