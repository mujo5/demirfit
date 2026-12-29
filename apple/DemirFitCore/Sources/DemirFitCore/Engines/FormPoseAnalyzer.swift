import Foundation

public enum FormAnalysisMode: String, CaseIterable, Identifiable, Sendable {
    case squat
    case press
    case hinge
    case curl

    public var id: String { rawValue }

    public var labelTR: String {
        switch self {
        case .squat: return "Squat / Bacak"
        case .press: return "Bench / İtiş"
        case .hinge: return "RDL / Çekiş"
        case .curl: return "Biceps Curl"
        }
    }

    public var shortLabelTR: String {
        switch self {
        case .squat: return "Squat"
        case .press: return "İtiş"
        case .hinge: return "RDL"
        case .curl: return "Curl"
        }
    }

    public static func recommended(for exercise: Exercise) -> FormAnalysisMode {
        let anim = exercise.animationType.lowercased()
        if anim.contains("curl") { return .curl }
        if anim.contains("rdl") || anim.contains("row") || anim.contains("deadlift") { return .hinge }
        if anim.contains("press") || anim.contains("dip") || anim.contains("push") { return .press }
        if anim.contains("squat") || anim.contains("lunge") || anim.contains("leg_press") { return .squat }

        if exercise.primaryMuscles.contains("biceps") { return .curl }
        if exercise.primaryMuscles.contains("hamstrings") || exercise.primaryMuscles.contains("lats") || exercise.primaryMuscles.contains("upper_back") { return .hinge }
        if exercise.primaryMuscles.contains("chest") || exercise.primaryMuscles.contains("triceps") || exercise.primaryMuscles.contains("front_delts") { return .press }
        return .squat
    }
}

public struct PosePoint2D: Sendable, Equatable {
    public let x: Double
    public let y: Double
    public let confidence: Double

    public init(x: Double, y: Double, confidence: Double = 1.0) {
        self.x = x
        self.y = y
        self.confidence = confidence
    }
}

public struct FormFrameMetrics: Sendable, Equatable {
    public let primaryAngleDeg: Int
    public let repCount: Int
    public let phaseLabelTR: String
    public let formCueTR: String
    public let isGoodDepth: Bool
    public let wristTrack: [PosePoint2D]

    public init(
        primaryAngleDeg: Int,
        repCount: Int,
        phaseLabelTR: String,
        formCueTR: String,
        isGoodDepth: Bool,
        wristTrack: [PosePoint2D]
    ) {
        self.primaryAngleDeg = primaryAngleDeg
        self.repCount = repCount
        self.phaseLabelTR = phaseLabelTR
        self.formCueTR = formCueTR
        self.isGoodDepth = isGoodDepth
        self.wristTrack = wristTrack
    }
}

public enum FormGeometry {
    public static func angleDegrees(a: PosePoint2D, vertex: PosePoint2D, c: PosePoint2D) -> Double {
        let v1x = a.x - vertex.x
        let v1y = a.y - vertex.y
        let v2x = c.x - vertex.x
        let v2y = c.y - vertex.y

        let mag1 = (v1x * v1x + v1y * v1y).squareRoot()
        let mag2 = (v2x * v2x + v2y * v2y).squareRoot()
        guard mag1 > 1e-6, mag2 > 1e-6 else { return 0 }

        let dot = v1x * v2x + v1y * v2y
        let cosAngle = max(-1.0, min(1.0, dot / (mag1 * mag2)))
        return acos(cosAngle) * 180.0 / .pi
    }
}

public final class LiveFormRepCounter {
    public private(set) var repCount: Int = 0
    public private(set) var inBottomPhase: Bool = false
    public private(set) var lowestAngleInRep: Double = 180.0
    public private(set) var wristTrack: [PosePoint2D] = []

    private let maxTrackPoints = 45

    public init() {}

    public func reset() {
        repCount = 0
        inBottomPhase = false
        lowestAngleInRep = 180.0
        wristTrack.removeAll()
    }

    public func process(
        shoulder: PosePoint2D?,
        elbow: PosePoint2D?,
        wrist: PosePoint2D?,
        hip: PosePoint2D?,
        knee: PosePoint2D?,
        ankle: PosePoint2D?,
        mode: FormAnalysisMode
    ) -> FormFrameMetrics {
        if let wrist, wrist.confidence >= 0.25 {
            wristTrack.append(wrist)
            if wristTrack.count > maxTrackPoints {
                wristTrack.removeFirst(wristTrack.count - maxTrackPoints)
            }
        }

        let angleOpt: Double?
        let bottomThreshold: Double
        let lockoutThreshold: Double
        let goodDepthThreshold: Double

        switch mode {
        case .squat:
            if let hip, let knee, let ankle {
                angleOpt = FormGeometry.angleDegrees(a: hip, vertex: knee, c: ankle)
            } else {
                angleOpt = nil
            }
            bottomThreshold = 98
            lockoutThreshold = 152
            goodDepthThreshold = 95

        case .press:
            if let shoulder, let elbow, let wrist {
                angleOpt = FormGeometry.angleDegrees(a: shoulder, vertex: elbow, c: wrist)
            } else {
                angleOpt = nil
            }
            bottomThreshold = 92
            lockoutThreshold = 150
            goodDepthThreshold = 90

        case .hinge:
            if let shoulder, let hip, let knee {
                angleOpt = FormGeometry.angleDegrees(a: shoulder, vertex: hip, c: knee)
            } else {
                angleOpt = nil
            }
            bottomThreshold = 108
            lockoutThreshold = 155
            goodDepthThreshold = 105

        case .curl:
            if let shoulder, let elbow, let wrist {
                angleOpt = FormGeometry.angleDegrees(a: shoulder, vertex: elbow, c: wrist)
            } else {
                angleOpt = nil
            }
            bottomThreshold = 62
            lockoutThreshold = 142
            goodDepthThreshold = 60
        }

        guard let angle = angleOpt else {
            return FormFrameMetrics(
                primaryAngleDeg: 0,
                repCount: repCount,
                phaseLabelTR: "Konumlan",
                formCueTR: "Vücudunun tamamı yan açıdan kadrajda olsun.",
                isGoodDepth: false,
                wristTrack: wristTrack
            )
        }

        let roundedAngle = Int(angle.rounded())
        var phaseLabel = "Hazır"
        var cue = ""
        var goodDepth = false

        if angle <= bottomThreshold {
            inBottomPhase = true
            lowestAngleInRep = min(lowestAngleInRep, angle)
            goodDepth = lowestAngleInRep <= goodDepthThreshold
            switch mode {
            case .squat:
                phaseLabel = goodDepth ? "İyi Derinlik" : "Alt Faz"
                cue = goodDepth ? "Sırt düz, şimdi yukarı it!" : "Biraz daha inebilirsin."
            case .press:
                phaseLabel = "Alt Faz"
                cue = "Göğüs hizasında kontrollü it!"
            case .hinge:
                phaseLabel = "Alt Menteşe"
                cue = "Kalçadan güçlü şekilde kalk."
            case .curl:
                phaseLabel = "Tepe Sıkıştırma"
                cue = "Yavaşça aşağı indir."
            }
        } else if inBottomPhase && angle >= lockoutThreshold {
            repCount += 1
            goodDepth = lowestAngleInRep <= goodDepthThreshold
            inBottomPhase = false
            lowestAngleInRep = 180.0
            phaseLabel = "Tekrar +\(repCount)"
            cue = goodDepth ? "Temiz tekrar! Derinlik harika." : "Tekrar tamamlandı, kontrolü koru."
        } else if inBottomPhase {
            goodDepth = lowestAngleInRep <= goodDepthThreshold
            phaseLabel = mode == .curl ? "İniş" : "Çıkış"
            cue = "Tam kilitlenme açısına kadar devam."
        } else {
            phaseLabel = mode == .curl ? "Kaldır" : "İniş"
            cue = "Kontrollü eksantrik tempo."
        }

        return FormFrameMetrics(
            primaryAngleDeg: roundedAngle,
            repCount: repCount,
            phaseLabelTR: phaseLabel,
            formCueTR: cue,
            isGoodDepth: goodDepth,
            wristTrack: wristTrack
        )
    }
}
