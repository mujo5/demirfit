import DemirFitCore
import Foundation
import simd

typealias Vec3 = SIMD3<Float>

enum TempoPhaseID: String, Sendable {
    case eccentric
    case bottomPause
    case concentric
    case topPause
    case isometric
    case cardio
}

struct TempoTimeline3D: Sendable {
    let eccentric: Double
    let bottomPause: Double
    let concentric: Double
    let topPause: Double
    let total: Double
    let isIsometric: Bool
    let isCardio: Bool
    let displayTempo: String
}

struct TempoSample3D: Sendable, Equatable {
    let phase: Float
    let phaseID: TempoPhaseID
    let labelTR: String
    let cueTR: String
    let accentRGB: SIMD3<Float>
}

enum CameraPreset3D: String, CaseIterable, Identifiable, Sendable {
    case threeQuarter = "3/4"
    case side = "Yan"
    case front = "Ön"
    case top = "Üst"

    var id: String { rawValue }

    var yaw: Float {
        switch self {
        case .threeQuarter: return 0.62
        case .side: return .pi / 2
        case .front: return 0.0
        case .top: return 0.35
        }
    }

    var pitch: Float {
        switch self {
        case .threeQuarter: return 0.26
        case .side: return 0.14
        case .front: return 0.16
        case .top: return 0.92
        }
    }
}

struct Pose3D: Sendable {
    var pelvis: Vec3
    var waist: Vec3
    var chest: Vec3
    var neck: Vec3
    var head: Vec3
    var shoulderL: Vec3
    var shoulderR: Vec3
    var elbowL: Vec3
    var elbowR: Vec3
    var wristL: Vec3
    var wristR: Vec3
    var handL: Vec3
    var handR: Vec3
    var hipL: Vec3
    var hipR: Vec3
    var kneeL: Vec3
    var kneeR: Vec3
    var ankleL: Vec3
    var ankleR: Vec3
    var footL: Vec3
    var footR: Vec3
}

enum Exercise3DPattern: String, Sendable {
    case barbellBenchPress
    case dumbbellBenchPress
    case dumbbellFloorPress
    case inclineDumbbellPress
    case smithInclinePress
    case chestPressMachine
    case pecDeckFly
    case cableChestFly
    case parallelBarDips
    case latPulldown
    case pullUp
    case assistedPullup
    case seatedCableRow
    case chestSupportedRow
    case barbellRow
    case oneArmDumbbellRow
    case cablePallofPress
    case cableFacePull
    case reversePecDeck
    case bandPullApart
    case shoulderPressMachine
    case seatedDumbbellShoulderPress
    case barbellOverheadPress
    case dumbbellLateralRaise
    case cableLateralRaise
    case ezBarCurl
    case preacherCurl
    case hammerCurl
    case inclineDumbbellCurl
    case tricepsPushdown
    case tricepsOverheadExtension
    case barbellBackSquat
    case hackSquat
    case gobletSquat
    case bulgarianSplitSquat
    case smithSquat
    case legPress45
    case recumbentBike
    case legExtension
    case seatedLegCurl
    case romanianDeadlift
    case backExtension45
    case hipThrust
    case standingCalfRaise
    case inclineTreadmillWalk
    case ellipticalCardio
    case farmerCarry
    case cableCrunch
    case declineCrunch
    case hangingLegRaise
    case deadBug
    case plank
}

enum EquipmentPropType: String, Sendable {
    case flatBenchBarbell
    case flatBenchDumbbells
    case floorMatDumbbells
    case inclineBenchDumbbells
    case smithInclineBench
    case chestPressMachine
    case pecDeckMachine
    case cableCrossoverFly
    case dipStation
    case latPulldownRig
    case pullupRig
    case assistedPullupRig
    case seatedCableRow
    case chestSupportedRowMachine
    case barbellFloor
    case benchOneDumbbell
    case cableSideTower
    case cableHighRope
    case reversePecDeckMachine
    case resistanceBand
    case shoulderPressMachine
    case uprightBenchDumbbells
    case squatRackBarbell
    case dumbbellsStanding
    case cableLowSingle
    case ezBarStanding
    case preacherCurlMachine
    case inclineCurlBench
    case cableTricepsHigh
    case hackSquatMachine
    case gobletDumbbell
    case bulgarianBench
    case smithSquatRack
    case legPress45Machine
    case recumbentBike
    case legExtensionMachine
    case legCurlMachine
    case hyperextension45
    case hipThrustBench
    case calfRaiseMachine
    case treadmill
    case elliptical
    case farmerDumbbells
    case cableCrunchStation
    case declineAbBench
    case floorMat
}

struct Resolved3DConfig: Sendable {
    let pattern: Exercise3DPattern
    let prop: EquipmentPropType
    let defaultYaw: Float
    let defaultPitch: Float
    let defaultDistance: Float
    let defaultTarget: Vec3
    let isIsometric: Bool
    let isCardio: Bool
}

struct MusclePadSpec: Sendable {
    let muscle: String
    let start: Vec3
    let end: Vec3?
    let radius: Float
    let isPrimary: Bool
}

enum Exercise3DKinematics {
    // MARK: - Math Helpers
    static func lerp(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
    static func lerp3(_ a: Vec3, _ b: Vec3, _ t: Float) -> Vec3 { a + (b - a) * t }
    static func clamp01(_ v: Float) -> Float { max(0, min(1, v)) }
    static func easeInOut(_ t: Double) -> Double {
        let c = max(0, min(1, t))
        return 0.5 - 0.5 * cos(c * .pi)
    }

    static func safeNorm(_ v: Vec3, fallback: Vec3 = Vec3(0, 1, 0)) -> Vec3 {
        let l = simd_length(v)
        return l > 0.0005 ? v / l : fallback
    }

    static func rotXAround(_ pt: Vec3, origin: Vec3, angleRad: Float) -> Vec3 {
        let dy = pt.y - origin.y
        let dz = pt.z - origin.z
        let c = cos(angleRad)
        let s = sin(angleRad)
        return Vec3(pt.x, origin.y + dy * c - dz * s, origin.z + dy * s + dz * c)
    }

    static func solveTwoBoneIK(root: Vec3, target: Vec3, len1: Float, len2: Float, poleHint: Vec3) -> Vec3 {
        let toTarget = target - root
        let maxReach = len1 + len2 - 0.004
        let minReach = abs(len1 - len2) + 0.004
        let dist = max(minReach, min(maxReach, simd_length(toTarget)))
        let dir = safeNorm(toTarget)

        let cosA = max(-1, min(1, (len1 * len1 + dist * dist - len2 * len2) / (2 * len1 * dist)))
        let along = len1 * cosA
        let perpLen = sqrt(max(0, len1 * len1 - along * along))

        let rawPole = poleHint - root
        let proj = dir * simd_dot(rawPole, dir)
        let perp = rawPole - proj
        let perpDir = simd_length(perp) > 0.0005
            ? simd_normalize(perp)
            : safeNorm(simd_cross(dir, Vec3(0, 1, 0)), fallback: Vec3(1, 0, 0))

        return root + dir * along + perpDir * perpLen
    }

    // MARK: - Tempo Engine
    static func parseTempo(_ tempo: String, isIsometric: Bool, isCardio: Bool) -> TempoTimeline3D {
        let clean = tempo.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = clean.lowercased(with: Locale(identifier: "tr_TR"))

        if isIsometric || lower.contains("izometrik") || lower.contains("sn") {
            return TempoTimeline3D(
                eccentric: 0,
                bottomPause: 0,
                concentric: 0,
                topPause: 4.0,
                total: 4.0,
                isIsometric: true,
                isCardio: false,
                displayTempo: clean.isEmpty ? "İzometrik" : clean
            )
        }
        if isCardio || lower.contains("sürekli") || lower.contains("interval") {
            return TempoTimeline3D(
                eccentric: 0.9,
                bottomPause: 0,
                concentric: 0.9,
                topPause: 0,
                total: 1.8,
                isIsometric: false,
                isCardio: true,
                displayTempo: clean.isEmpty ? "Sürekli Tempo" : clean
            )
        }

        let parts = clean.split(separator: "-").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        if parts.count >= 4 {
            let ecc = max(0.5, parts[0])
            let bot = max(0, parts[1])
            let con = max(0.5, parts[2])
            let top = max(0, parts[3])
            return TempoTimeline3D(
                eccentric: ecc,
                bottomPause: bot,
                concentric: con,
                topPause: top,
                total: max(1.5, ecc + bot + con + top),
                isIsometric: false,
                isCardio: false,
                displayTempo: clean
            )
        }

        return TempoTimeline3D(
            eccentric: 2.5,
            bottomPause: 0.5,
            concentric: 1.2,
            topPause: 0.4,
            total: 4.6,
            isIsometric: false,
            isCardio: false,
            displayTempo: clean.isEmpty ? "3-0-1-1" : clean
        )
    }

    static func sampleTempo(elapsed: Double, timeline: TempoTimeline3D) -> TempoSample3D {
        if timeline.isIsometric {
            let cyc = elapsed.truncatingRemainder(dividingBy: timeline.total)
            let norm = cyc < 0 ? cyc + timeline.total : cyc
            let pulse = Float(0.5 + 0.5 * sin((norm / timeline.total) * .pi * 2))
            return TempoSample3D(
                phase: 0.65 + pulse * 0.25,
                phaseID: .isometric,
                labelTR: "İzometrik · Sabit Gerilim",
                cueTR: "Core sıkılı, düzenli nefes al",
                accentRGB: SIMD3(0.22, 0.74, 0.97)
            )
        }
        if timeline.isCardio {
            let cyc = elapsed.truncatingRemainder(dividingBy: timeline.total)
            let norm = cyc < 0 ? cyc + timeline.total : cyc
            let u = norm / timeline.total
            return TempoSample3D(
                phase: Float((sin(u * .pi * 2 - .pi / 2) + 1) / 2),
                phaseID: .cardio,
                labelTR: "Ritmik Tempo · Sürekli Akış",
                cueTR: "Omuzlar gevşek, burundan ritmik nefes",
                accentRGB: SIMD3(0.18, 0.83, 0.75)
            )
        }

        var t = elapsed.truncatingRemainder(dividingBy: timeline.total)
        if t < 0 { t += timeline.total }
        let eEnd = timeline.eccentric
        let bEnd = eEnd + timeline.bottomPause
        let cEnd = bEnd + timeline.concentric

        if t < eEnd {
            let u = easeInOut(t / timeline.eccentric)
            return TempoSample3D(
                phase: Float(1.0 - u),
                phaseID: .eccentric,
                labelTR: "Eksantrik · Kontrollü İndir",
                cueTR: "Nefes al · Ağırlığı yavaşça kontrol et",
                accentRGB: SIMD3(0.22, 0.74, 0.97)
            )
        }
        if t < bEnd {
            return TempoSample3D(
                phase: 0.0,
                phaseID: .bottomPause,
                labelTR: "Alt Gerilim · Kısa Bekle",
                cueTR: "Yaylanmadan gerilimi koru",
                accentRGB: SIMD3(0.98, 0.75, 0.14)
            )
        }
        if t < cEnd {
            let u = easeInOut((t - bEnd) / timeline.concentric)
            return TempoSample3D(
                phase: Float(u),
                phaseID: .concentric,
                labelTR: "Konsantrik · Güçlü İt / Çek",
                cueTR: "Nefes ver · Hedef kası aktif et",
                accentRGB: SIMD3(0.20, 0.83, 0.60)
            )
        }
        return TempoSample3D(
            phase: 1.0,
            phaseID: .topPause,
            labelTR: timeline.topPause > 0 ? "Tepe Kasılma · Sıkıştır" : "Konsantrik · Tepe",
            cueTR: "1 sn kontrollü sıkıştır, bırakma",
            accentRGB: SIMD3(0.98, 0.44, 0.52)
        )
    }

    // MARK: - 52 Exercise Resolution
    static func resolve(for exercise: Exercise) -> Resolved3DConfig {
        let side = (Float(1.18), Float(0.22), Float(3.35), Vec3(0, 0.90, 0))
        let bench = (Float(0.78), Float(0.32), Float(3.05), Vec3(0, 0.70, 0))
        let front34 = (Float(0.56), Float(0.24), Float(3.25), Vec3(0, 0.96, 0))
        let top34 = (Float(0.42), Float(0.72), Float(3.20), Vec3(0, 0.92, 0))
        let lowBench = (Float(1.02), Float(0.26), Float(3.15), Vec3(0, 0.55, 0))
        let pull = (Float(0.72), Float(0.22), Float(3.65), Vec3(0, 1.08, 0))

        func cfg(
            _ p: Exercise3DPattern,
            _ prop: EquipmentPropType,
            _ cam: (Float, Float, Float, Vec3),
            iso: Bool = false,
            cardio: Bool = false
        ) -> Resolved3DConfig {
            Resolved3DConfig(
                pattern: p, prop: prop,
                defaultYaw: cam.0, defaultPitch: cam.1, defaultDistance: cam.2, defaultTarget: cam.3,
                isIsometric: iso, isCardio: cardio
            )
        }

        switch exercise.id {
        case "barbell-bench-press": return cfg(.barbellBenchPress, .flatBenchBarbell, bench)
        case "flat-bench-dumbbell-press": return cfg(.dumbbellBenchPress, .flatBenchDumbbells, bench)
        case "dumbbell-floor-press": return cfg(.dumbbellFloorPress, .floorMatDumbbells, lowBench)
        case "incline-dumbbell-press": return cfg(.inclineDumbbellPress, .inclineBenchDumbbells, bench)
        case "smith-incline-press": return cfg(.smithInclinePress, .smithInclineBench, bench)
        case "chest-press-machine": return cfg(.chestPressMachine, .chestPressMachine, side)
        case "pec-deck-fly": return cfg(.pecDeckFly, .pecDeckMachine, top34)
        case "cable-chest-fly": return cfg(.cableChestFly, .cableCrossoverFly, front34)
        case "parallel-bar-dips": return cfg(.parallelBarDips, .dipStation, front34)

        case "lat-pulldown": return cfg(.latPulldown, .latPulldownRig, front34)
        case "pull-up": return cfg(.pullUp, .pullupRig, pull)
        case "assisted-pullup-machine": return cfg(.assistedPullup, .assistedPullupRig, pull)
        case "seated-cable-row": return cfg(.seatedCableRow, .seatedCableRow, side)
        case "chest-supported-row-machine": return cfg(.chestSupportedRow, .chestSupportedRowMachine, side)
        case "barbell-bent-over-row": return cfg(.barbellRow, .barbellFloor, side)
        case "one-arm-dumbbell-row": return cfg(.oneArmDumbbellRow, .benchOneDumbbell, side)
        case "cable-pallof-press": return cfg(.cablePallofPress, .cableSideTower, front34)
        case "cable-face-pull": return cfg(.cableFacePull, .cableHighRope, side)
        case "reverse-pec-deck": return cfg(.reversePecDeck, .reversePecDeckMachine, top34)
        case "band-pull-apart": return cfg(.bandPullApart, .resistanceBand, front34)

        case "shoulder-press-machine": return cfg(.shoulderPressMachine, .shoulderPressMachine, front34)
        case "seated-dumbbell-shoulder-press": return cfg(.seatedDumbbellShoulderPress, .uprightBenchDumbbells, front34)
        case "barbell-overhead-press": return cfg(.barbellOverheadPress, .squatRackBarbell, pull)
        case "dumbbell-lateral-raise": return cfg(.dumbbellLateralRaise, .dumbbellsStanding, front34)
        case "cable-lateral-raise": return cfg(.cableLateralRaise, .cableLowSingle, front34)

        case "ez-bar-curl": return cfg(.ezBarCurl, .ezBarStanding, front34)
        case "preacher-curl-machine": return cfg(.preacherCurl, .preacherCurlMachine, side)
        case "dumbbell-hammer-curl": return cfg(.hammerCurl, .dumbbellsStanding, front34)
        case "incline-dumbbell-curl": return cfg(.inclineDumbbellCurl, .inclineCurlBench, side)
        case "triceps-rope-pushdown": return cfg(.tricepsPushdown, .cableTricepsHigh, side)
        case "triceps-overhead-extension": return cfg(.tricepsOverheadExtension, .cableTricepsHigh, side)

        case "barbell-back-squat": return cfg(.barbellBackSquat, .squatRackBarbell, side)
        case "hack-squat": return cfg(.hackSquat, .hackSquatMachine, side)
        case "goblet-squat": return cfg(.gobletSquat, .gobletDumbbell, front34)
        case "dumbbell-bulgarian-split-squat": return cfg(.bulgarianSplitSquat, .bulgarianBench, side)
        case "smith-machine-squat": return cfg(.smithSquat, .smithSquatRack, side)
        case "leg-press-45": return cfg(.legPress45, .legPress45Machine, side)
        case "interval-bike-elliptical": return cfg(.recumbentBike, .recumbentBike, side, cardio: true)
        case "leg-extension": return cfg(.legExtension, .legExtensionMachine, side)
        case "seated-leg-curl": return cfg(.seatedLegCurl, .legCurlMachine, side)
        case "romanian-deadlift": return cfg(.romanianDeadlift, .barbellFloor, side)
        case "back-extension-45": return cfg(.backExtension45, .hyperextension45, side)
        case "hip-thrust": return cfg(.hipThrust, .hipThrustBench, lowBench)
        case "standing-calf-raise": return cfg(.standingCalfRaise, .calfRaiseMachine, side)
        case "incline-treadmill-walk": return cfg(.inclineTreadmillWalk, .treadmill, side, cardio: true)
        case "elliptical-zone2-cardio": return cfg(.ellipticalCardio, .elliptical, side, cardio: true)
        case "dumbbell-wrist-farmer-carry": return cfg(.farmerCarry, .farmerDumbbells, front34, iso: true)

        case "cable-crunch": return cfg(.cableCrunch, .cableCrunchStation, side)
        case "decline-weighted-crunch": return cfg(.declineCrunch, .declineAbBench, lowBench)
        case "hanging-leg-raise": return cfg(.hangingLegRaise, .pullupRig, pull)
        case "dead-bug": return cfg(.deadBug, .floorMat, lowBench)
        case "plank": return cfg(.plank, .floorMat, lowBench, iso: true)
        default:
            switch exercise.animationType {
            case "bench_press": return cfg(.barbellBenchPress, .flatBenchBarbell, bench)
            case "incline_press": return cfg(.inclineDumbbellPress, .inclineBenchDumbbells, bench)
            case "chest_press_machine": return cfg(.chestPressMachine, .chestPressMachine, side)
            case "pec_deck": return cfg(.pecDeckFly, .pecDeckMachine, top34)
            case "dips": return cfg(.parallelBarDips, .dipStation, front34)
            case "lat_pulldown": return cfg(.latPulldown, .latPulldownRig, front34)
            case "pullup": return cfg(.pullUp, .pullupRig, pull)
            case "cable_row": return cfg(.seatedCableRow, .seatedCableRow, side)
            case "row_machine": return cfg(.chestSupportedRow, .chestSupportedRowMachine, side)
            case "barbell_row": return cfg(.barbellRow, .barbellFloor, side)
            case "leg_press": return cfg(.legPress45, .legPress45Machine, side)
            case "leg_extension": return cfg(.legExtension, .legExtensionMachine, side)
            case "leg_curl": return cfg(.seatedLegCurl, .legCurlMachine, side)
            case "rdl": return cfg(.romanianDeadlift, .barbellFloor, side)
            case "hip_thrust": return cfg(.hipThrust, .hipThrustBench, lowBench)
            case "calf_raise": return cfg(.standingCalfRaise, .calfRaiseMachine, side)
            case "shoulder_press": return cfg(.seatedDumbbellShoulderPress, .uprightBenchDumbbells, front34)
            case "lateral_raise": return cfg(.dumbbellLateralRaise, .dumbbellsStanding, front34)
            case "face_pull": return cfg(.cableFacePull, .cableHighRope, side)
            case "bicep_curl": return cfg(.ezBarCurl, .ezBarStanding, front34)
            case "triceps_pushdown": return cfg(.tricepsPushdown, .cableTricepsHigh, side)
            case "cable_crunch": return cfg(.cableCrunch, .cableCrunchStation, side)
            case "leg_raise": return cfg(.hangingLegRaise, .pullupRig, pull)
            case "plank": return cfg(.plank, .floorMat, lowBench, iso: true)
            default: return cfg(.barbellBackSquat, .squatRackBarbell, side)
            }
        }
    }

    private static let backClearance: Float = 0.135
    private static let seatClearance: Float = 0.125

    // MARK: - Torso Builders
    private static func seatedTorso(seatY: Float = 0.48, backZ: Float = -0.04, leanRad: Float = 0) -> (Vec3, Vec3, Vec3, Vec3, Vec3, Vec3, Vec3, Vec3, Vec3) {
        let pY = seatY + seatClearance
        let pelvis = Vec3(0, pY, backZ)
        let waist = rotXAround(Vec3(0, pY + 0.18, backZ), origin: pelvis, angleRad: leanRad)
        let chest = rotXAround(Vec3(0, pY + 0.42, backZ), origin: pelvis, angleRad: leanRad)
        let neck = rotXAround(Vec3(0, pY + 0.56, backZ), origin: pelvis, angleRad: leanRad)
        let head = rotXAround(Vec3(0, pY + 0.70, backZ + 0.01), origin: pelvis, angleRad: leanRad)
        return (pelvis, waist, chest, neck, head, chest + Vec3(0.19, 0.03, 0), chest + Vec3(-0.19, 0.03, 0), Vec3(0.10, pY, backZ + 0.03), Vec3(-0.10, pY, backZ + 0.03))
    }

    private static func lyingTorso(benchY: Float = 0.48, inclineDeg: Float = 0, pivotZ: Float = 0.08) -> (Vec3, Vec3, Vec3, Vec3, Vec3, Vec3, Vec3, Vec3, Vec3) {
        let rad = inclineDeg * .pi / 180
        let spineDir = Vec3(0, sin(rad), -cos(rad))
        let normal = Vec3(0, cos(rad), sin(rad))
        let pivot = Vec3(0, benchY, pivotZ)
        func at(_ along: Float, _ off: Float = backClearance) -> Vec3 { pivot + normal * off + spineDir * along }
        let pelvis = at(0.06)
        let waist = at(0.24)
        let chest = at(0.46)
        let neck = at(0.60)
        let head = at(0.73, backClearance + 0.01)
        return (pelvis, waist, chest, neck, head, chest + Vec3(0.19, 0, 0), chest + Vec3(-0.19, 0, 0), pelvis + Vec3(0.10, 0, 0), pelvis + Vec3(-0.10, 0, 0))
    }

    private static func hingeTorso(pelvisY: Float, pelvisZ: Float, leanRad: Float) -> (Vec3, Vec3, Vec3, Vec3, Vec3, Vec3, Vec3, Vec3, Vec3) {
        let pelvis = Vec3(0, pelvisY, pelvisZ)
        let waist = rotXAround(Vec3(0, pelvisY + 0.18, pelvisZ), origin: pelvis, angleRad: leanRad)
        let chest = rotXAround(Vec3(0, pelvisY + 0.42, pelvisZ), origin: pelvis, angleRad: leanRad)
        let neck = rotXAround(Vec3(0, pelvisY + 0.57, pelvisZ), origin: pelvis, angleRad: leanRad)
        let head = rotXAround(Vec3(0, pelvisY + 0.70, pelvisZ + 0.01), origin: pelvis, angleRad: leanRad)
        return (pelvis, waist, chest, neck, head, chest + Vec3(0.20, 0.03, 0), chest + Vec3(-0.20, 0.03, 0), Vec3(0.11, pelvisY - 0.02, pelvisZ), Vec3(-0.11, pelvisY - 0.02, pelvisZ))
    }

    private static func buildIKPose(
        _ t: (Vec3, Vec3, Vec3, Vec3, Vec3, Vec3, Vec3, Vec3, Vec3),
        handL: Vec3, handR: Vec3,
        elbowPoleL: Vec3, elbowPoleR: Vec3,
        ankleL: Vec3, ankleR: Vec3,
        kneePoleL: Vec3, kneePoleR: Vec3,
        footOffsetL: Vec3 = Vec3(0, -0.04, 0.14),
        footOffsetR: Vec3 = Vec3(0, -0.04, 0.14)
    ) -> Pose3D {
        let eL = solveTwoBoneIK(root: t.5, target: handL, len1: 0.29, len2: 0.27, poleHint: elbowPoleL)
        let eR = solveTwoBoneIK(root: t.6, target: handR, len1: 0.29, len2: 0.27, poleHint: elbowPoleR)
        let kL = solveTwoBoneIK(root: t.7, target: ankleL, len1: 0.43, len2: 0.42, poleHint: kneePoleL)
        let kR = solveTwoBoneIK(root: t.8, target: ankleR, len1: 0.43, len2: 0.42, poleHint: kneePoleR)
        return Pose3D(
            pelvis: t.0, waist: t.1, chest: t.2, neck: t.3, head: t.4,
            shoulderL: t.5, shoulderR: t.6,
            elbowL: eL, elbowR: eR,
            wristL: lerp3(eL, handL, 0.85), wristR: lerp3(eR, handR, 0.85),
            handL: handL, handR: handR,
            hipL: t.7, hipR: t.8,
            kneeL: kL, kneeR: kR,
            ankleL: ankleL, ankleR: ankleR,
            footL: ankleL + footOffsetL, footR: ankleR + footOffsetR
        )
    }

    // MARK: - Pose Sampler (All 52 Exercises)
    static func samplePose(pattern: Exercise3DPattern, rawPhase: Float) -> (pose: Pose3D, contraction: Float, trackPoint: Vec3) {
        let p = clamp01(rawPhase)

        switch pattern {
        case .barbellBenchPress, .dumbbellBenchPress, .dumbbellFloorPress:
            let isFloor = pattern == .dumbbellFloorPress
            let isDB = pattern != .barbellBenchPress
            let bY: Float = isFloor ? 0.025 : 0.48
            let t = lyingTorso(benchY: bY, inclineDeg: 0, pivotZ: isFloor ? 0.10 : 0.12)
            let lift = p * 0.36
            let spread: Float = isDB ? lerp(0.32, 0.19, p) : 0.34
            let hL = Vec3(spread, t.2.y + 0.18 + lift, t.2.z + 0.02)
            let hR = Vec3(-spread, t.2.y + 0.18 + lift, t.2.z + 0.02)
            let aL = Vec3(isFloor ? 0.18 : 0.20, 0.08, isFloor ? 0.68 : 0.56)
            let aR = Vec3(isFloor ? -0.18 : -0.20, 0.08, isFloor ? 0.68 : 0.56)
            let elY = max(bY + 0.06, t.2.y - 0.03)
            let pose = buildIKPose(t, handL: hL, handR: hR,
                elbowPoleL: Vec3(0.45, elY, t.2.z + 0.14), elbowPoleR: Vec3(-0.45, elY, t.2.z + 0.14),
                ankleL: aL, ankleR: aR,
                kneePoleL: Vec3(0.22, isFloor ? 0.46 : 0.56, 0.46), kneePoleR: Vec3(-0.22, isFloor ? 0.46 : 0.56, 0.46))
            return (pose, p, lerp3(hL, hR, 0.5))

        case .inclineDumbbellPress, .smithInclinePress:
            let isSmith = pattern == .smithInclinePress
            let t = lyingTorso(benchY: 0.48, inclineDeg: 32, pivotZ: 0.08)
            let lift = p * 0.36
            let spread: Float = isSmith ? 0.32 : lerp(0.30, 0.16, p)
            let hL = Vec3(spread, t.5.y + 0.16 + lift, t.5.z + 0.12 - p * 0.03)
            let hR = Vec3(-spread, t.6.y + 0.16 + lift, t.6.z + 0.12 - p * 0.03)
            let pose = buildIKPose(t, handL: hL, handR: hR,
                elbowPoleL: Vec3(0.46, t.5.y - 0.08, t.5.z + 0.16), elbowPoleR: Vec3(-0.46, t.6.y - 0.08, t.6.z + 0.16),
                ankleL: Vec3(0.20, 0.08, 0.56), ankleR: Vec3(-0.20, 0.08, 0.56),
                kneePoleL: Vec3(0.22, 0.54, 0.46), kneePoleR: Vec3(-0.22, 0.54, 0.46))
            return (pose, p, lerp3(hL, hR, 0.5))

        case .chestPressMachine:
            let t = seatedTorso(seatY: 0.50, backZ: -0.06, leanRad: -0.08)
            let push = p * 0.38
            let hL = Vec3(lerp(0.30, 0.22, p), t.5.y - 0.04, t.5.z + 0.18 + push)
            let hR = Vec3(lerp(-0.30, -0.22, p), t.6.y - 0.04, t.6.z + 0.18 + push)
            let pose = buildIKPose(t, handL: hL, handR: hR,
                elbowPoleL: Vec3(0.52, t.5.y - 0.10, t.5.z + 0.02), elbowPoleR: Vec3(-0.52, t.6.y - 0.10, t.6.z + 0.02),
                ankleL: Vec3(0.16, 0.08, 0.42), ankleR: Vec3(-0.16, 0.08, 0.42),
                kneePoleL: Vec3(0.17, 0.52, 0.42), kneePoleR: Vec3(-0.17, 0.52, 0.42))
            return (pose, p, hL)

        case .pecDeckFly, .cableChestFly:
            let isCable = pattern == .cableChestFly
            let t = isCable ? hingeTorso(pelvisY: 0.92, pelvisZ: 0, leanRad: 0.12) : seatedTorso(seatY: 0.50, backZ: -0.06, leanRad: 0)
            let angle = lerp(1.22, 0.18, p)
            let hL = Vec3(sin(angle) * 0.52, t.2.y - 0.02, t.2.z + cos(angle) * 0.52)
            let hR = Vec3(-sin(angle) * 0.52, t.2.y - 0.02, t.2.z + cos(angle) * 0.52)
            let pose = buildIKPose(t, handL: hL, handR: hR,
                elbowPoleL: Vec3(0.50, t.2.y - 0.04, t.2.z + 0.12), elbowPoleR: Vec3(-0.50, t.2.y - 0.04, t.2.z + 0.12),
                ankleL: Vec3(0.16, 0.08, isCable ? 0.24 : 0.42), ankleR: Vec3(-0.16, 0.08, isCable ? -0.18 : 0.42),
                kneePoleL: Vec3(0.17, 0.50, 0.35), kneePoleR: Vec3(-0.17, 0.50, isCable ? -0.10 : 0.35))
            return (pose, p, hL)

        case .parallelBarDips:
            let drop = (1 - p) * 0.24
            let t = hingeTorso(pelvisY: 0.96 - drop, pelvisZ: 0, leanRad: 0.22)
            let pose = buildIKPose(t, handL: Vec3(0.28, 1.18, 0.02), handR: Vec3(-0.28, 1.18, 0.02),
                elbowPoleL: Vec3(0.36, 1.38 - drop * 0.4, -0.26), elbowPoleR: Vec3(-0.36, 1.38 - drop * 0.4, -0.26),
                ankleL: Vec3(0.10, 0.42 - drop, -0.26), ankleR: Vec3(-0.10, 0.42 - drop, -0.26),
                kneePoleL: Vec3(0.11, 0.54 - drop, 0.14), kneePoleR: Vec3(-0.11, 0.54 - drop, 0.14))
            return (pose, p, t.2)

        case .latPulldown:
            let t = seatedTorso(seatY: 0.50, backZ: 0, leanRad: -0.12)
            let barY = lerp(1.66, 1.05, p)
            let hL = Vec3(lerp(0.42, 0.32, p), barY, 0.06)
            let hR = Vec3(lerp(-0.42, -0.32, p), barY, 0.06)
            let pose = buildIKPose(t, handL: hL, handR: hR,
                elbowPoleL: Vec3(0.44, lerp(1.36, 0.94, p), -0.05), elbowPoleR: Vec3(-0.44, lerp(1.36, 0.94, p), -0.05),
                ankleL: Vec3(0.16, 0.08, 0.40), ankleR: Vec3(-0.16, 0.08, 0.40),
                kneePoleL: Vec3(0.16, 0.56, 0.40), kneePoleR: Vec3(-0.16, 0.56, 0.40))
            return (pose, p, lerp3(hL, hR, 0.5))

        case .pullUp, .assistedPullup:
            let lift = p * 0.40
            let t = hingeTorso(pelvisY: 0.96 + lift, pelvisZ: 0, leanRad: -0.08)
            let isA = pattern == .assistedPullup
            let pose = buildIKPose(t, handL: Vec3(0.34, 2.02, 0), handR: Vec3(-0.34, 2.02, 0),
                elbowPoleL: Vec3(0.44, 1.66 + lift * 0.5, 0.08), elbowPoleR: Vec3(-0.44, 1.66 + lift * 0.5, 0.08),
                ankleL: Vec3(0.10, (isA ? 0.50 : 0.28) + lift, isA ? -0.30 : -0.18), ankleR: Vec3(-0.10, (isA ? 0.50 : 0.28) + lift, isA ? -0.30 : -0.18),
                kneePoleL: Vec3(0.11, 0.52 + lift, 0.08), kneePoleR: Vec3(-0.11, 0.52 + lift, 0.08))
            return (pose, p, t.2)

        case .seatedCableRow, .chestSupportedRow:
            let isS = pattern == .chestSupportedRow
            let t = seatedTorso(seatY: 0.50, backZ: -0.10, leanRad: isS ? 0.16 : lerp(0.18, -0.05, p))
            let handZ = lerp(0.56, 0.14, p)
            let hL = Vec3(isS ? 0.24 : 0.10, t.1.y + 0.14, handZ)
            let hR = Vec3(isS ? -0.24 : -0.10, t.1.y + 0.14, handZ)
            let pose = buildIKPose(t, handL: hL, handR: hR,
                elbowPoleL: Vec3(0.32, t.1.y + 0.12, -0.22), elbowPoleR: Vec3(-0.32, t.1.y + 0.12, -0.22),
                ankleL: Vec3(0.14, 0.20, 0.62), ankleR: Vec3(-0.14, 0.20, 0.62),
                kneePoleL: Vec3(0.15, 0.48, 0.34), kneePoleR: Vec3(-0.15, 0.48, 0.34))
            return (pose, p, lerp3(hL, hR, 0.5))

        case .barbellRow:
            let t = hingeTorso(pelvisY: 0.86, pelvisZ: -0.06, leanRad: 0.85)
            let pull = p * 0.36
            let hL = Vec3(0.28, 0.56 + pull, 0.36 - p * 0.14)
            let hR = Vec3(-0.28, 0.56 + pull, 0.36 - p * 0.14)
            let pose = buildIKPose(t, handL: hL, handR: hR,
                elbowPoleL: Vec3(0.34, 1.18, -0.04), elbowPoleR: Vec3(-0.34, 1.18, -0.04),
                ankleL: Vec3(0.16, 0.08, 0.04), ankleR: Vec3(-0.16, 0.08, 0.04),
                kneePoleL: Vec3(0.17, 0.46, 0.18), kneePoleR: Vec3(-0.17, 0.46, 0.18))
            return (pose, p, lerp3(hL, hR, 0.5))

        case .oneArmDumbbellRow:
            let t = hingeTorso(pelvisY: 0.86, pelvisZ: -0.02, leanRad: 1.12)
            let pull = p * 0.36
            let hR = Vec3(-0.24, 0.48 + pull, 0.28 - p * 0.12)
            let pose = buildIKPose(t, handL: Vec3(0.16, 0.52, 0.42), handR: hR,
                elbowPoleL: Vec3(0.22, 0.82, 0.40), elbowPoleR: Vec3(-0.34, 1.12, -0.02),
                ankleL: Vec3(0.14, 0.08, 0.10), ankleR: Vec3(-0.18, 0.08, -0.18),
                kneePoleL: Vec3(0.14, 0.48, 0.22), kneePoleR: Vec3(-0.18, 0.44, -0.06))
            return (pose, p, hR)

        case .cablePallofPress:
            let t = hingeTorso(pelvisY: 0.90, pelvisZ: 0, leanRad: 0.06)
            let push = p * 0.38
            let hL = Vec3(0.05, t.2.y - 0.12, 0.16 + push)
            let hR = Vec3(-0.05, t.2.y - 0.12, 0.16 + push)
            let pose = buildIKPose(t, handL: hL, handR: hR,
                elbowPoleL: Vec3(0.28, t.2.y - 0.18, 0.10), elbowPoleR: Vec3(-0.28, t.2.y - 0.18, 0.10),
                ankleL: Vec3(0.18, 0.08, 0), ankleR: Vec3(-0.18, 0.08, 0),
                kneePoleL: Vec3(0.20, 0.48, 0.14), kneePoleR: Vec3(-0.20, 0.48, 0.14))
            return (pose, p, lerp3(hL, hR, 0.5))

        case .cableFacePull:
            let t = hingeTorso(pelvisY: 0.92, pelvisZ: 0, leanRad: -0.06)
            let pull = p * 0.40
            let hL = Vec3(lerp(0.10, 0.26, p), 1.50, 0.52 - pull)
            let hR = Vec3(lerp(-0.10, -0.26, p), 1.50, 0.52 - pull)
            let pose = buildIKPose(t, handL: hL, handR: hR,
                elbowPoleL: Vec3(0.46, 1.44, 0.08 - p * 0.18), elbowPoleR: Vec3(-0.46, 1.44, 0.08 - p * 0.18),
                ankleL: Vec3(0.16, 0.08, 0.22), ankleR: Vec3(-0.16, 0.08, -0.18),
                kneePoleL: Vec3(0.18, 0.50, 0.24), kneePoleR: Vec3(-0.18, 0.50, -0.08))
            return (pose, p, lerp3(hL, hR, 0.5))

        case .reversePecDeck, .bandPullApart:
            let isB = pattern == .bandPullApart
            let t = isB ? hingeTorso(pelvisY: 0.94, pelvisZ: 0, leanRad: 0) : seatedTorso(seatY: 0.50, backZ: 0.04, leanRad: 0.08)
            let ang = lerp(0.12, 1.38, p)
            let hL = Vec3(sin(ang) * 0.52, t.2.y + 0.02, t.2.z + cos(ang) * 0.52)
            let hR = Vec3(-sin(ang) * 0.52, t.2.y + 0.02, t.2.z + cos(ang) * 0.52)
            let pose = buildIKPose(t, handL: hL, handR: hR,
                elbowPoleL: Vec3(0.42, t.2.y, t.2.z + 0.14), elbowPoleR: Vec3(-0.42, t.2.y, t.2.z + 0.14),
                ankleL: Vec3(0.16, 0.08, isB ? 0 : 0.36), ankleR: Vec3(-0.16, 0.08, isB ? 0 : 0.36),
                kneePoleL: Vec3(0.18, 0.50, isB ? 0.06 : 0.34), kneePoleR: Vec3(-0.18, 0.50, isB ? 0.06 : 0.34))
            return (pose, p, hL)

        case .shoulderPressMachine, .seatedDumbbellShoulderPress, .barbellOverheadPress:
            let isSt = pattern == .barbellOverheadPress
            let t = isSt ? hingeTorso(pelvisY: 0.94, pelvisZ: 0, leanRad: -0.03) : seatedTorso(seatY: 0.50, backZ: -0.06, leanRad: -0.05)
            let lift = p * 0.44
            let spread: Float = pattern == .seatedDumbbellShoulderPress ? lerp(0.32, 0.22, p) : 0.30
            let hL = Vec3(spread, t.5.y + 0.08 + lift, t.5.z + 0.06 - p * 0.04)
            let hR = Vec3(-spread, t.6.y + 0.08 + lift, t.6.z + 0.06 - p * 0.04)
            let pose = buildIKPose(t, handL: hL, handR: hR,
                elbowPoleL: Vec3(0.42, t.5.y - 0.12 + lift * 0.35, t.5.z + 0.08), elbowPoleR: Vec3(-0.42, t.6.y - 0.12 + lift * 0.35, t.6.z + 0.08),
                ankleL: Vec3(0.16, 0.08, isSt ? 0 : 0.42), ankleR: Vec3(-0.16, 0.08, isSt ? 0 : 0.42),
                kneePoleL: Vec3(0.18, 0.50, isSt ? 0.06 : 0.42), kneePoleR: Vec3(-0.18, 0.50, isSt ? 0.06 : 0.42))
            return (pose, p, lerp3(hL, hR, 0.5))

        case .dumbbellLateralRaise:
            let t = hingeTorso(pelvisY: 0.94, pelvisZ: 0, leanRad: 0.04)
            let ang = lerp(0.16, 1.50, p)
            let hL = Vec3(0.20 + sin(ang) * 0.52, t.5.y - cos(ang) * 0.52, t.5.z + 0.06)
            let hR = Vec3(-0.20 - sin(ang) * 0.52, t.6.y - cos(ang) * 0.52, t.6.z + 0.06)
            let pose = buildIKPose(t, handL: hL, handR: hR,
                elbowPoleL: Vec3(0.48, t.5.y - 0.18 + p * 0.16, -0.04), elbowPoleR: Vec3(-0.48, t.6.y - 0.18 + p * 0.16, -0.04),
                ankleL: Vec3(0.14, 0.08, 0), ankleR: Vec3(-0.14, 0.08, 0),
                kneePoleL: Vec3(0.15, 0.50, 0.04), kneePoleR: Vec3(-0.15, 0.50, 0.04))
            return (pose, p, hL)

        case .cableLateralRaise:
            let t = hingeTorso(pelvisY: 0.94, pelvisZ: 0, leanRad: 0.04)
            let ang = lerp(0.10, 1.48, p)
            let hL = Vec3(0.20 + sin(ang) * 0.52, t.5.y - cos(ang) * 0.52, t.5.z + 0.06)
            let pose = buildIKPose(t, handL: hL, handR: Vec3(-0.26, 0.90, 0.06),
                elbowPoleL: Vec3(0.48, t.5.y - 0.18 + p * 0.16, -0.02), elbowPoleR: Vec3(-0.34, 1.12, 0),
                ankleL: Vec3(0.15, 0.08, 0), ankleR: Vec3(-0.15, 0.08, 0),
                kneePoleL: Vec3(0.16, 0.50, 0.04), kneePoleR: Vec3(-0.16, 0.50, 0.04))
            return (pose, p, hL)

        case .ezBarCurl, .hammerCurl:
            let t = hingeTorso(pelvisY: 0.94, pelvisZ: 0, leanRad: 0)
            let eL = Vec3(0.22, 1.12, 0.04)
            let eR = Vec3(-0.22, 1.12, 0.04)
            let ang = lerp(-1.35, 1.12, p)
            let hL = Vec3(0.22, eL.y + sin(ang) * 0.27, eL.z + cos(ang) * 0.27)
            let hR = Vec3(-0.22, eR.y + sin(ang) * 0.27, eR.z + cos(ang) * 0.27)
            let pose = Pose3D(pelvis: t.0, waist: t.1, chest: t.2, neck: t.3, head: t.4,
                shoulderL: t.5, shoulderR: t.6, elbowL: eL, elbowR: eR,
                wristL: lerp3(eL, hL, 0.86), wristR: lerp3(eR, hR, 0.86), handL: hL, handR: hR,
                hipL: t.7, hipR: t.8, kneeL: Vec3(0.12, 0.50, 0.02), kneeR: Vec3(-0.12, 0.50, 0.02),
                ankleL: Vec3(0.12, 0.08, 0), ankleR: Vec3(-0.12, 0.08, 0),
                footL: Vec3(0.12, 0.04, 0.14), footR: Vec3(-0.12, 0.04, 0.14))
            return (pose, p, lerp3(hL, hR, 0.5))

        case .preacherCurl:
            let t = seatedTorso(seatY: 0.50, backZ: -0.06, leanRad: 0.28)
            let eL = Vec3(0.20, 0.86, 0.30)
            let eR = Vec3(-0.20, 0.86, 0.30)
            let ang = lerp(-0.55, 1.32, p)
            let hL = Vec3(0.20, eL.y + sin(ang) * 0.27, eL.z + cos(ang) * 0.27)
            let hR = Vec3(-0.20, eR.y + sin(ang) * 0.27, eR.z + cos(ang) * 0.27)
            let pose = Pose3D(pelvis: t.0, waist: t.1, chest: t.2, neck: t.3, head: t.4,
                shoulderL: t.5, shoulderR: t.6, elbowL: eL, elbowR: eR,
                wristL: lerp3(eL, hL, 0.86), wristR: lerp3(eR, hR, 0.86), handL: hL, handR: hR,
                hipL: t.7, hipR: t.8, kneeL: Vec3(0.14, 0.50, 0.34), kneeR: Vec3(-0.14, 0.50, 0.34),
                ankleL: Vec3(0.14, 0.08, 0.34), ankleR: Vec3(-0.14, 0.08, 0.34),
                footL: Vec3(0.14, 0.04, 0.48), footR: Vec3(-0.14, 0.04, 0.48))
            return (pose, p, lerp3(hL, hR, 0.5))

        case .inclineDumbbellCurl:
            let t = lyingTorso(benchY: 0.48, inclineDeg: 52, pivotZ: 0.08)
            let eL = Vec3(0.25, t.5.y - 0.25, t.5.z + 0.08)
            let eR = Vec3(-0.25, t.6.y - 0.25, t.6.z + 0.08)
            let ang = lerp(-1.35, 1.15, p)
            let hL = Vec3(0.25, eL.y + sin(ang) * 0.27, eL.z + cos(ang) * 0.27)
            let hR = Vec3(-0.25, eR.y + sin(ang) * 0.27, eR.z + cos(ang) * 0.27)
            let pose = Pose3D(pelvis: t.0, waist: t.1, chest: t.2, neck: t.3, head: t.4,
                shoulderL: t.5, shoulderR: t.6, elbowL: eL, elbowR: eR,
                wristL: lerp3(eL, hL, 0.86), wristR: lerp3(eR, hR, 0.86), handL: hL, handR: hR,
                hipL: t.7, hipR: t.8, kneeL: Vec3(0.18, 0.48, 0.44), kneeR: Vec3(-0.18, 0.48, 0.44),
                ankleL: Vec3(0.18, 0.08, 0.52), ankleR: Vec3(-0.18, 0.08, 0.52),
                footL: Vec3(0.18, 0.04, 0.66), footR: Vec3(-0.18, 0.04, 0.66))
            return (pose, p, hL)

        case .tricepsPushdown:
            let t = hingeTorso(pelvisY: 0.94, pelvisZ: 0, leanRad: 0.14)
            let eL = Vec3(0.22, 1.14, 0.10)
            let eR = Vec3(-0.22, 1.14, 0.10)
            let ang = lerp(0.86, -1.24, p)
            let hL = Vec3(lerp(0.12, 0.22, p), eL.y + sin(ang) * 0.27, eL.z + cos(ang) * 0.27)
            let hR = Vec3(lerp(-0.12, -0.22, p), eR.y + sin(ang) * 0.27, eR.z + cos(ang) * 0.27)
            let pose = Pose3D(pelvis: t.0, waist: t.1, chest: t.2, neck: t.3, head: t.4,
                shoulderL: t.5, shoulderR: t.6, elbowL: eL, elbowR: eR,
                wristL: lerp3(eL, hL, 0.86), wristR: lerp3(eR, hR, 0.86), handL: hL, handR: hR,
                hipL: t.7, hipR: t.8, kneeL: Vec3(0.14, 0.50, 0.06), kneeR: Vec3(-0.14, 0.50, 0.06),
                ankleL: Vec3(0.14, 0.08, 0), ankleR: Vec3(-0.14, 0.08, 0),
                footL: Vec3(0.14, 0.04, 0.14), footR: Vec3(-0.14, 0.04, 0.14))
            return (pose, p, lerp3(hL, hR, 0.5))

        case .tricepsOverheadExtension:
            let t = hingeTorso(pelvisY: 0.94, pelvisZ: 0, leanRad: 0.22)
            let eL = Vec3(0.14, 1.62, 0.18)
            let eR = Vec3(-0.14, 1.62, 0.18)
            let ang = lerp(-2.2, 0.15, p)
            let hL = Vec3(0.10, eL.y + sin(ang) * 0.26, eL.z + cos(ang) * 0.26)
            let hR = Vec3(-0.10, eR.y + sin(ang) * 0.26, eR.z + cos(ang) * 0.26)
            let pose = Pose3D(pelvis: t.0, waist: t.1, chest: t.2, neck: t.3, head: t.4,
                shoulderL: t.5, shoulderR: t.6, elbowL: eL, elbowR: eR,
                wristL: lerp3(eL, hL, 0.86), wristR: lerp3(eR, hR, 0.86), handL: hL, handR: hR,
                hipL: t.7, hipR: t.8, kneeL: Vec3(0.14, 0.50, 0.18), kneeR: Vec3(-0.14, 0.50, -0.10),
                ankleL: Vec3(0.14, 0.08, 0.22), ankleR: Vec3(-0.14, 0.08, -0.22),
                footL: Vec3(0.14, 0.04, 0.36), footR: Vec3(-0.14, 0.04, -0.08))
            return (pose, p, lerp3(hL, hR, 0.5))

        case .barbellBackSquat, .smithSquat, .gobletSquat:
            let isG = pattern == .gobletSquat
            let isS = pattern == .smithSquat
            let depth = 1 - p
            let t = hingeTorso(pelvisY: lerp(0.94, 0.48, depth), pelvisZ: lerp(0, isS ? -0.16 : -0.24, depth), leanRad: lerp(0.06, isG ? 0.36 : isS ? 0.30 : 0.56, depth))
            let hL = isG ? t.2 + Vec3(0.09, -0.06, 0.22) : t.5 + Vec3(0.12, 0.08, -0.06)
            let hR = isG ? t.2 + Vec3(-0.09, -0.06, 0.22) : t.6 + Vec3(-0.12, 0.08, -0.06)
            let pose = buildIKPose(t, handL: hL, handR: hR,
                elbowPoleL: isG ? t.2 + Vec3(0.24, -0.20, 0.14) : t.5 + Vec3(0.38, -0.24, -0.08),
                elbowPoleR: isG ? t.2 + Vec3(-0.24, -0.20, 0.14) : t.6 + Vec3(-0.38, -0.24, -0.08),
                ankleL: Vec3(0.19, 0.08, 0), ankleR: Vec3(-0.19, 0.08, 0),
                kneePoleL: Vec3(0.25, 0.52, 0.28), kneePoleR: Vec3(-0.25, 0.52, 0.28))
            return (pose, depth, isG ? lerp3(hL, hR, 0.5) : t.5 + Vec3(-0.20, 0.05, -0.06))

        case .hackSquat:
            let depth = 1 - p
            let slide = depth * 0.44
            let t = hingeTorso(pelvisY: 0.96 - slide * 0.80, pelvisZ: -0.18 - slide * 0.48, leanRad: -0.34)
            let pose = buildIKPose(t, handL: t.5 + Vec3(0.10, 0.02, 0.16), handR: t.6 + Vec3(-0.10, 0.02, 0.16),
                elbowPoleL: t.5 + Vec3(0.34, -0.20, 0.10), elbowPoleR: t.6 + Vec3(-0.34, -0.20, 0.10),
                ankleL: Vec3(0.17, 0.18, 0.24), ankleR: Vec3(-0.17, 0.18, 0.24),
                kneePoleL: Vec3(0.20, 0.58, 0.32), kneePoleR: Vec3(-0.20, 0.58, 0.32))
            return (pose, depth, t.0)

        case .bulgarianSplitSquat:
            let depth = 1 - p
            let pY = lerp(0.92, 0.56, depth)
            let t = hingeTorso(pelvisY: pY, pelvisZ: 0.04, leanRad: 0.20 * depth)
            let pose = buildIKPose(t, handL: Vec3(0.26, pY - 0.16, 0.06), handR: Vec3(-0.26, pY - 0.16, 0.06),
                elbowPoleL: Vec3(0.26, pY + 0.18, 0.04), elbowPoleR: Vec3(-0.26, pY + 0.18, 0.04),
                ankleL: Vec3(0.13, 0.08, 0.36), ankleR: Vec3(-0.13, 0.44, -0.46),
                kneePoleL: Vec3(0.14, 0.48, 0.40), kneePoleR: Vec3(-0.14, 0.22, -0.14))
            return (pose, depth, t.0)

        case .legPress45:
            let push = p * 0.24
            let t = lyingTorso(benchY: 0.44, inclineDeg: 34, pivotZ: 0.04)
            let fL = Vec3(0.16, 0.84 + push * 0.65, 0.56 + push * 0.65)
            let fR = Vec3(-0.16, 0.84 + push * 0.65, 0.56 + push * 0.65)
            let pose = buildIKPose(t, handL: Vec3(0.28, 0.56, 0.14), handR: Vec3(-0.28, 0.56, 0.14),
                elbowPoleL: Vec3(0.32, 0.64, -0.06), elbowPoleR: Vec3(-0.32, 0.64, -0.06),
                ankleL: fL, ankleR: fR,
                kneePoleL: Vec3(0.18, 1.08, 0.16), kneePoleR: Vec3(-0.18, 1.08, 0.16),
                footOffsetL: Vec3(0, 0.12, 0.06), footOffsetR: Vec3(0, 0.12, 0.06))
            return (pose, p, lerp3(fL, fR, 0.5))

        case .recumbentBike:
            let a = p * .pi * 2
            let c = Vec3(0, 0.44, 0.50)
            let t = seatedTorso(seatY: 0.46, backZ: -0.16, leanRad: -0.26)
            let fL = c + Vec3(0.15, sin(a) * 0.16, cos(a) * 0.16)
            let fR = c + Vec3(-0.15, sin(a + .pi) * 0.16, cos(a + .pi) * 0.16)
            let pose = buildIKPose(t, handL: Vec3(0.28, 0.52, -0.02), handR: Vec3(-0.28, 0.52, -0.02),
                elbowPoleL: Vec3(0.30, 0.72, -0.16), elbowPoleR: Vec3(-0.30, 0.72, -0.16),
                ankleL: fL, ankleR: fR,
                kneePoleL: Vec3(0.16, 0.76, 0.28), kneePoleR: Vec3(-0.16, 0.76, 0.28))
            return (pose, (sin(a) + 1) / 2, fL)

        case .legExtension, .seatedLegCurl:
            let isExt = pattern == .legExtension
            let t = seatedTorso(seatY: 0.52, backZ: -0.08, leanRad: isExt ? -0.08 : -0.04)
            let ang: Float = isExt ? lerp(-1.52, -0.06, p) : lerp(-0.14, -1.68, p)
            let kL = Vec3(0.12, 0.52, 0.30)
            let kR = Vec3(-0.12, 0.52, 0.30)
            let aL = Vec3(0.12, kL.y + sin(ang) * 0.42, kL.z + cos(ang) * 0.42)
            let aR = Vec3(-0.12, kR.y + sin(ang) * 0.42, kR.z + cos(ang) * 0.42)
            let hL = Vec3(0.25, isExt ? 0.54 : 0.62, isExt ? 0.14 : 0.20)
            let hR = Vec3(-0.25, isExt ? 0.54 : 0.62, isExt ? 0.14 : 0.20)
            let eL = solveTwoBoneIK(root: t.5, target: hL, len1: 0.29, len2: 0.27, poleHint: Vec3(0.34, 0.74, -0.02))
            let eR = solveTwoBoneIK(root: t.6, target: hR, len1: 0.29, len2: 0.27, poleHint: Vec3(-0.34, 0.74, -0.02))
            let pose = Pose3D(pelvis: t.0, waist: t.1, chest: t.2, neck: t.3, head: t.4,
                shoulderL: t.5, shoulderR: t.6, elbowL: eL, elbowR: eR,
                wristL: lerp3(eL, hL, 0.85), wristR: lerp3(eR, hR, 0.85), handL: hL, handR: hR,
                hipL: t.7, hipR: t.8, kneeL: kL, kneeR: kR, ankleL: aL, ankleR: aR,
                footL: aL + Vec3(0, isExt ? 0.08 : -0.02, isExt ? 0.08 : 0.12),
                footR: aR + Vec3(0, isExt ? 0.08 : -0.02, isExt ? 0.08 : 0.12))
            return (pose, p, lerp3(aL, aR, 0.5))

        case .romanianDeadlift:
            let hinge = 1 - p
            let t = hingeTorso(pelvisY: lerp(0.92, 0.84, hinge), pelvisZ: lerp(0, -0.22, hinge), leanRad: lerp(0.06, 1.24, hinge))
            let hL = Vec3(0.26, lerp(0.76, 0.42, hinge), lerp(0.14, 0.22, hinge))
            let hR = Vec3(-0.26, lerp(0.76, 0.42, hinge), lerp(0.14, 0.22, hinge))
            let pose = buildIKPose(t, handL: hL, handR: hR,
                elbowPoleL: Vec3(0.26, t.5.y - 0.16, t.5.z), elbowPoleR: Vec3(-0.26, t.6.y - 0.16, t.6.z),
                ankleL: Vec3(0.14, 0.08, 0), ankleR: Vec3(-0.14, 0.08, 0),
                kneePoleL: Vec3(0.14, 0.48, 0.12), kneePoleR: Vec3(-0.14, 0.48, 0.12))
            return (pose, hinge, lerp3(hL, hR, 0.5))

        case .backExtension45:
            let t = hingeTorso(pelvisY: 0.76, pelvisZ: 0, leanRad: lerp(1.52, 0.72, p))
            let pose = buildIKPose(t, handL: t.2 + Vec3(0.12, 0.06, 0.14), handR: t.2 + Vec3(-0.12, 0.06, 0.14),
                elbowPoleL: t.2 + Vec3(0.28, -0.10, 0.04), elbowPoleR: t.2 + Vec3(-0.28, -0.10, 0.04),
                ankleL: Vec3(0.14, 0.24, -0.52), ankleR: Vec3(-0.14, 0.24, -0.52),
                kneePoleL: Vec3(0.14, 0.50, -0.26), kneePoleR: Vec3(-0.14, 0.50, -0.26))
            return (pose, p, t.2)

        case .hipThrust:
            let hipY = lerp(0.24, 0.58, p)
            let pelvis = Vec3(0, hipY, 0.18)
            let chest = Vec3(0, 0.58, -0.22)
            let t = (pelvis, lerp3(pelvis, chest, 0.44), chest, Vec3(0, 0.62, -0.38), Vec3(0, 0.72, -0.48),
                     chest + Vec3(0.19, 0, 0), chest + Vec3(-0.19, 0, 0),
                     pelvis + Vec3(0.10, 0, 0), pelvis + Vec3(-0.10, 0, 0))
            let pose = buildIKPose(t, handL: Vec3(0.24, hipY + 0.10, 0.16), handR: Vec3(-0.24, hipY + 0.10, 0.16),
                elbowPoleL: Vec3(0.32, 0.50, -0.10), elbowPoleR: Vec3(-0.32, 0.50, -0.10),
                ankleL: Vec3(0.18, 0.08, 0.58), ankleR: Vec3(-0.18, 0.08, 0.58),
                kneePoleL: Vec3(0.20, 0.54, 0.56), kneePoleR: Vec3(-0.20, 0.54, 0.56))
            return (pose, p, pelvis + Vec3(0, 0.12, 0))

        case .standingCalfRaise:
            let lift = p * 0.12
            let t = hingeTorso(pelvisY: 0.96 + lift, pelvisZ: 0, leanRad: 0)
            let pose = buildIKPose(t, handL: t.5 + Vec3(0.08, -0.02, 0.16), handR: t.6 + Vec3(-0.08, -0.02, 0.16),
                elbowPoleL: Vec3(0.32, t.5.y - 0.18, 0.02), elbowPoleR: Vec3(-0.32, t.6.y - 0.18, 0.02),
                ankleL: Vec3(0.13, 0.10 + lift, 0), ankleR: Vec3(-0.13, 0.10 + lift, 0),
                kneePoleL: Vec3(0.13, 0.52 + lift, 0.03), kneePoleR: Vec3(-0.13, 0.52 + lift, 0.03),
                footOffsetL: Vec3(0, -0.06 - lift * 0.6, 0.12), footOffsetR: Vec3(0, -0.06 - lift * 0.6, 0.12))
            return (pose, p, t.0)

        case .inclineTreadmillWalk:
            let a = p * .pi * 2
            let t = hingeTorso(pelvisY: 1.06, pelvisZ: 0, leanRad: 0.10)
            let aL = Vec3(0.13, 0.22 + max(0, sin(a)) * 0.12, cos(a) * 0.28)
            let aR = Vec3(-0.13, 0.22 + max(0, sin(a + .pi)) * 0.12, cos(a + .pi) * 0.28)
            let pose = buildIKPose(t, handL: Vec3(0.24, 1.18, 0.16 - cos(a) * 0.18), handR: Vec3(-0.24, 1.18, 0.16 - cos(a + .pi) * 0.18),
                elbowPoleL: Vec3(0.26, 1.24, -0.10), elbowPoleR: Vec3(-0.26, 1.24, -0.10),
                ankleL: aL, ankleR: aR, kneePoleL: Vec3(0.14, 0.62, 0.22), kneePoleR: Vec3(-0.14, 0.62, 0.22))
            return (pose, (sin(a) + 1) / 2, aL)

        case .ellipticalCardio:
            let a = p * .pi * 2
            let t = hingeTorso(pelvisY: 1.08, pelvisZ: 0, leanRad: 0.06)
            let hL = Vec3(0.24, 1.38, 0.30 - cos(a) * 0.20)
            let hR = Vec3(-0.24, 1.38, 0.30 - cos(a + .pi) * 0.20)
            let pose = buildIKPose(t, handL: hL, handR: hR,
                elbowPoleL: Vec3(0.30, 1.26, 0.02), elbowPoleR: Vec3(-0.30, 1.26, 0.02),
                ankleL: Vec3(0.15, 0.28 + sin(a) * 0.11, cos(a) * 0.24),
                ankleR: Vec3(-0.15, 0.28 + sin(a + .pi) * 0.11, cos(a + .pi) * 0.24),
                kneePoleL: Vec3(0.15, 0.66, 0.22), kneePoleR: Vec3(-0.15, 0.66, 0.22))
            return (pose, (sin(a) + 1) / 2, hL)

        case .farmerCarry:
            let sway = (p - 0.5) * 0.04
            let t = hingeTorso(pelvisY: 0.94 + abs(sway) * 0.4, pelvisZ: 0, leanRad: 0)
            let hL = Vec3(0.28, 0.78, 0.02 + sway)
            let hR = Vec3(-0.28, 0.78, 0.02 - sway)
            let pose = buildIKPose(t, handL: hL, handR: hR,
                elbowPoleL: Vec3(0.30, 1.12, 0), elbowPoleR: Vec3(-0.30, 1.12, 0),
                ankleL: Vec3(0.13, 0.08, sway * 1.4), ankleR: Vec3(-0.13, 0.08, -sway * 1.4),
                kneePoleL: Vec3(0.14, 0.50, 0.04), kneePoleR: Vec3(-0.14, 0.50, 0.04))
            return (pose, 0.78, hL)

        case .cableCrunch:
            let t = hingeTorso(pelvisY: 0.46, pelvisZ: -0.06, leanRad: lerp(0.16, 1.28, p))
            let pose = buildIKPose(t, handL: t.4 + Vec3(0.14, 0.02, 0.12), handR: t.4 + Vec3(-0.14, 0.02, 0.12),
                elbowPoleL: t.2 + Vec3(0.24, 0.06, 0.20), elbowPoleR: t.2 + Vec3(-0.24, 0.06, 0.20),
                ankleL: Vec3(0.14, 0.08, -0.44), ankleR: Vec3(-0.14, 0.08, -0.44),
                kneePoleL: Vec3(0.14, 0.08, -0.02), kneePoleR: Vec3(-0.14, 0.08, -0.02))
            return (pose, p, t.4)

        case .declineCrunch:
            let t = lyingTorso(benchY: 0.44, inclineDeg: lerp(12, 48, p), pivotZ: 0.16)
            let pose = buildIKPose(t, handL: t.2 + Vec3(0.10, 0.08, 0.14), handR: t.2 + Vec3(-0.10, 0.08, 0.14),
                elbowPoleL: t.2 + Vec3(0.28, 0.04, 0.06), elbowPoleR: t.2 + Vec3(-0.28, 0.04, 0.06),
                ankleL: Vec3(0.16, 0.44, 0.62), ankleR: Vec3(-0.16, 0.44, 0.62),
                kneePoleL: Vec3(0.16, 0.72, 0.44), kneePoleR: Vec3(-0.16, 0.72, 0.44))
            return (pose, p, t.4)

        case .hangingLegRaise:
            let t = hingeTorso(pelvisY: 1.14, pelvisZ: 0, leanRad: -0.04)
            let r = p * 1.45
            let aL = Vec3(0.11, 1.12 - cos(r) * 0.78, sin(r) * 0.78)
            let aR = Vec3(-0.11, 1.12 - cos(r) * 0.78, sin(r) * 0.78)
            let pose = buildIKPose(t, handL: Vec3(0.30, 2.02, 0), handR: Vec3(-0.30, 2.02, 0),
                elbowPoleL: Vec3(0.32, 1.72, 0.04), elbowPoleR: Vec3(-0.32, 1.72, 0.04),
                ankleL: aL, ankleR: aR,
                kneePoleL: Vec3(0.11, 0.88 + p * 0.24, 0.16 + p * 0.30), kneePoleR: Vec3(-0.11, 0.88 + p * 0.24, 0.16 + p * 0.30))
            return (pose, p, lerp3(aL, aR, 0.5))

        case .deadBug:
            let t = lyingTorso(benchY: 0.025, inclineDeg: 0, pivotZ: 0.10)
            let hL = Vec3(0.18, lerp(0.68, 0.24, p), lerp(-0.30, -0.78, p))
            let aR = Vec3(-0.14, lerp(0.54, 0.16, p), lerp(0.18, 0.86, p))
            let pose = buildIKPose(t, handL: hL, handR: Vec3(-0.18, 0.68, -0.30),
                elbowPoleL: Vec3(0.24, 0.36, -0.44), elbowPoleR: Vec3(-0.24, 0.36, -0.30),
                ankleL: Vec3(0.14, 0.54, 0.18), ankleR: aR,
                kneePoleL: Vec3(0.14, 0.54, 0.06), kneePoleR: Vec3(-0.14, lerp(0.54, 0.24, p), lerp(0.06, 0.48, p)))
            return (pose, p, aR)

        case .plank:
            let b = (p - 0.5) * 0.015
            let pelvis = Vec3(0, 0.42 + b, 0.06)
            let waist = Vec3(0, 0.44 + b, -0.14)
            let chest = Vec3(0, 0.46 + b, -0.36)
            let neck = Vec3(0, 0.48 + b, -0.50)
            let head = Vec3(0, 0.50 + b, -0.62)
            let pose = Pose3D(
                pelvis: pelvis, waist: waist, chest: chest, neck: neck, head: head,
                shoulderL: chest + Vec3(0.19, 0, 0), shoulderR: chest + Vec3(-0.19, 0, 0),
                elbowL: Vec3(0.19, 0.08, -0.36), elbowR: Vec3(-0.19, 0.08, -0.36),
                wristL: Vec3(0.14, 0.08, -0.60), wristR: Vec3(-0.14, 0.08, -0.60),
                handL: Vec3(0.12, 0.07, -0.66), handR: Vec3(-0.12, 0.07, -0.66),
                hipL: pelvis + Vec3(0.10, -0.02, 0), hipR: pelvis + Vec3(-0.10, -0.02, 0),
                kneeL: Vec3(0.11, 0.24, 0.44), kneeR: Vec3(-0.11, 0.24, 0.44),
                ankleL: Vec3(0.11, 0.08, 0.80), ankleR: Vec3(-0.11, 0.08, 0.80),
                footL: Vec3(0.11, 0.06, 0.84), footR: Vec3(-0.11, 0.06, 0.84)
            )
            return (pose, 0.72 + b * 6, waist)
        }
    }

    static func sampleTrajectory(pattern: Exercise3DPattern, steps: Int = 24) -> [Vec3] {
        (0...steps).map { samplePose(pattern: pattern, rawPhase: Float($0) / Float(steps)).trackPoint }
    }

    // MARK: - Anatomical Muscle Pads (17 Muscles)
    static func musclePads(for pose: Pose3D, primary: [String], secondary: [String]) -> [MusclePadSpec] {
        var pads: [MusclePadSpec] = []
        let fwd = safeNorm(simd_cross(pose.shoulderL - pose.shoulderR, pose.chest - pose.pelvis), fallback: Vec3(0, 0, 1))
        let up = safeNorm(pose.chest - pose.pelvis)
        let left = safeNorm(pose.shoulderL - pose.shoulderR, fallback: Vec3(1, 0, 0))

        func append(_ m: String, isPrimary: Bool) {
            let scale: Float = isPrimary ? 1.0 : 0.88
            switch m {
            case "chest", "upper_chest":
                let bias: Float = m == "upper_chest" ? 0.05 : -0.02
                let c = pose.chest + fwd * 0.085 + up * bias
                pads.append(MusclePadSpec(muscle: m, start: c + left * 0.08, end: nil, radius: 0.072 * scale, isPrimary: isPrimary))
                pads.append(MusclePadSpec(muscle: m, start: c - left * 0.08, end: nil, radius: 0.072 * scale, isPrimary: isPrimary))
            case "lats":
                pads.append(MusclePadSpec(muscle: m, start: pose.waist + left * 0.13 - fwd * 0.06, end: pose.chest + left * 0.16 - fwd * 0.05, radius: 0.055 * scale, isPrimary: isPrimary))
                pads.append(MusclePadSpec(muscle: m, start: pose.waist - left * 0.13 - fwd * 0.06, end: pose.chest - left * 0.16 - fwd * 0.05, radius: 0.055 * scale, isPrimary: isPrimary))
            case "upper_back":
                let b = pose.chest - fwd * 0.09
                pads.append(MusclePadSpec(muscle: m, start: b + left * 0.09, end: nil, radius: 0.068 * scale, isPrimary: isPrimary))
                pads.append(MusclePadSpec(muscle: m, start: b - left * 0.09, end: nil, radius: 0.068 * scale, isPrimary: isPrimary))
            case "lower_back":
                let lb = lerp3(pose.pelvis, pose.waist, 0.65) - fwd * 0.09
                pads.append(MusclePadSpec(muscle: m, start: lb + left * 0.05, end: nil, radius: 0.056 * scale, isPrimary: isPrimary))
                pads.append(MusclePadSpec(muscle: m, start: lb - left * 0.05, end: nil, radius: 0.056 * scale, isPrimary: isPrimary))
            case "front_delts", "side_delts", "rear_delts":
                let off = m == "front_delts" ? fwd * 0.045 : (m == "rear_delts" ? -fwd * 0.045 : Vec3(0, 0.02, 0))
                pads.append(MusclePadSpec(muscle: m, start: pose.shoulderL + off + left * 0.025, end: nil, radius: 0.068 * scale, isPrimary: isPrimary))
                pads.append(MusclePadSpec(muscle: m, start: pose.shoulderR + off - left * 0.025, end: nil, radius: 0.068 * scale, isPrimary: isPrimary))
            case "biceps":
                pads.append(MusclePadSpec(muscle: m, start: lerp3(pose.shoulderL, pose.elbowL, 0.34), end: lerp3(pose.shoulderL, pose.elbowL, 0.72), radius: 0.052 * scale, isPrimary: isPrimary))
                pads.append(MusclePadSpec(muscle: m, start: lerp3(pose.shoulderR, pose.elbowR, 0.34), end: lerp3(pose.shoulderR, pose.elbowR, 0.72), radius: 0.052 * scale, isPrimary: isPrimary))
            case "triceps":
                pads.append(MusclePadSpec(muscle: m, start: lerp3(pose.shoulderL, pose.elbowL, 0.36) - fwd * 0.025, end: lerp3(pose.shoulderL, pose.elbowL, 0.76) - fwd * 0.025, radius: 0.052 * scale, isPrimary: isPrimary))
                pads.append(MusclePadSpec(muscle: m, start: lerp3(pose.shoulderR, pose.elbowR, 0.36) - fwd * 0.025, end: lerp3(pose.shoulderR, pose.elbowR, 0.76) - fwd * 0.025, radius: 0.052 * scale, isPrimary: isPrimary))
            case "forearms":
                pads.append(MusclePadSpec(muscle: m, start: lerp3(pose.elbowL, pose.wristL, 0.25), end: lerp3(pose.elbowL, pose.wristL, 0.80), radius: 0.042 * scale, isPrimary: isPrimary))
                pads.append(MusclePadSpec(muscle: m, start: lerp3(pose.elbowR, pose.wristR, 0.25), end: lerp3(pose.elbowR, pose.wristR, 0.80), radius: 0.042 * scale, isPrimary: isPrimary))
            case "quads":
                pads.append(MusclePadSpec(muscle: m, start: lerp3(pose.hipL, pose.kneeL, 0.28) + Vec3(0, 0.01, 0.032), end: lerp3(pose.hipL, pose.kneeL, 0.76) + Vec3(0, 0.01, 0.032), radius: 0.072 * scale, isPrimary: isPrimary))
                pads.append(MusclePadSpec(muscle: m, start: lerp3(pose.hipR, pose.kneeR, 0.28) + Vec3(0, 0.01, 0.032), end: lerp3(pose.hipR, pose.kneeR, 0.76) + Vec3(0, 0.01, 0.032), radius: 0.072 * scale, isPrimary: isPrimary))
            case "hamstrings":
                pads.append(MusclePadSpec(muscle: m, start: lerp3(pose.hipL, pose.kneeL, 0.28) + Vec3(0, 0, -0.042), end: lerp3(pose.hipL, pose.kneeL, 0.76) + Vec3(0, 0, -0.042), radius: 0.064 * scale, isPrimary: isPrimary))
                pads.append(MusclePadSpec(muscle: m, start: lerp3(pose.hipR, pose.kneeR, 0.28) + Vec3(0, 0, -0.042), end: lerp3(pose.hipR, pose.kneeR, 0.76) + Vec3(0, 0, -0.042), radius: 0.064 * scale, isPrimary: isPrimary))
            case "glutes":
                pads.append(MusclePadSpec(muscle: m, start: pose.hipL - fwd * 0.075, end: nil, radius: 0.088 * scale, isPrimary: isPrimary))
                pads.append(MusclePadSpec(muscle: m, start: pose.hipR - fwd * 0.075, end: nil, radius: 0.088 * scale, isPrimary: isPrimary))
            case "calves":
                pads.append(MusclePadSpec(muscle: m, start: lerp3(pose.kneeL, pose.ankleL, 0.24) + Vec3(0, 0, -0.035), end: lerp3(pose.kneeL, pose.ankleL, 0.62) + Vec3(0, 0, -0.035), radius: 0.052 * scale, isPrimary: isPrimary))
                pads.append(MusclePadSpec(muscle: m, start: lerp3(pose.kneeR, pose.ankleR, 0.24) + Vec3(0, 0, -0.035), end: lerp3(pose.kneeR, pose.ankleR, 0.62) + Vec3(0, 0, -0.035), radius: 0.052 * scale, isPrimary: isPrimary))
            case "abs":
                pads.append(MusclePadSpec(muscle: m, start: lerp3(pose.pelvis, pose.waist, 0.55) + fwd * 0.088, end: lerp3(pose.waist, pose.chest, 0.45) + fwd * 0.088, radius: 0.068 * scale, isPrimary: isPrimary))
            case "obliques":
                pads.append(MusclePadSpec(muscle: m, start: pose.waist + left * 0.115, end: nil, radius: 0.058 * scale, isPrimary: isPrimary))
                pads.append(MusclePadSpec(muscle: m, start: pose.waist - left * 0.115, end: nil, radius: 0.058 * scale, isPrimary: isPrimary))
            default: break
            }
        }

        primary.forEach { append($0, isPrimary: true) }
        secondary.forEach { append($0, isPrimary: false) }
        return pads
    }

    // MARK: - Biomechanical Joint Angle Computation
    static func angleDeg(a: Vec3, vertex: Vec3, b: Vec3) -> Float {
        let v1 = safeNorm(a - vertex, fallback: Vec3(0, 1, 0))
        let v2 = safeNorm(b - vertex, fallback: Vec3(0, 1, 0))
        let c = max(-1.0 as Float, min(1.0 as Float, simd_dot(v1, v2)))
        return acos(c) * 180.0 / .pi
    }

    static func computeJointAngles(for pose: Pose3D) -> JointAngles3D {
        let elbowL = angleDeg(a: pose.shoulderL, vertex: pose.elbowL, b: pose.wristL)
        let elbowR = angleDeg(a: pose.shoulderR, vertex: pose.elbowR, b: pose.wristR)
        let kneeL = angleDeg(a: pose.hipL, vertex: pose.kneeL, b: pose.ankleL)
        let kneeR = angleDeg(a: pose.hipR, vertex: pose.kneeR, b: pose.ankleR)
        let hipL = angleDeg(a: pose.chest, vertex: pose.hipL, b: pose.kneeL)
        let hipR = angleDeg(a: pose.chest, vertex: pose.hipR, b: pose.kneeR)
        let torsoDir = safeNorm(pose.chest - pose.pelvis, fallback: Vec3(0, 1, 0))
        let torsoLean = acos(max(-1.0 as Float, min(1.0 as Float, simd_dot(torsoDir, Vec3(0, 1, 0))))) * 180.0 / .pi
        return JointAngles3D(
            elbowDeg: Int(round((elbowL + elbowR) * 0.5)),
            kneeDeg: Int(round((kneeL + kneeR) * 0.5)),
            hipDeg: Int(round((hipL + hipR) * 0.5)),
            torsoLeanDeg: Int(round(torsoLean))
        )
    }
}

struct JointAngles3D: Sendable, Equatable {
    let elbowDeg: Int
    let kneeDeg: Int
    let hipDeg: Int
    let torsoLeanDeg: Int
}

enum ModelLayerMode: String, CaseIterable, Identifiable, Sendable {
    case athletic = "Atletik"
    case anatomy = "Anatomi"
    case biomechanics = "Biyomekanik"

    var id: String { rawValue }
}
