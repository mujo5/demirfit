import Foundation

public enum ExerciseMotionProfile: String, Codable, Sendable, CaseIterable {
    case verticalPress = "vertical_press"
    case horizontalPull = "horizontal_pull"
    case curlArc = "curl_arc"
    case lowerBody = "lower_body"

    public var labelTR: String {
        switch self {
        case .verticalPress: return "Dikey İtiş"
        case .horizontalPull: return "Yatay Çekiş"
        case .curlArc: return "Curl Yayı"
        case .lowerBody: return "Alt Vücut"
        }
    }

    public var upperThreshold: Double {
        switch self {
        case .verticalPress: return 0.18
        case .horizontalPull: return 0.15
        case .curlArc: return 0.22
        case .lowerBody: return 0.20
        }
    }

    public var lowerThreshold: Double {
        switch self {
        case .verticalPress: return -0.16
        case .horizontalPull: return -0.14
        case .curlArc: return -0.20
        case .lowerBody: return -0.18
        }
    }

    public var minRepDurationSec: TimeInterval {
        switch self {
        case .verticalPress: return 0.70
        case .horizontalPull: return 0.65
        case .curlArc: return 0.55
        case .lowerBody: return 0.85
        }
    }

    /// Projects 3D wrist linear acceleration + pitch rotation onto the primary movement axis.
    public func project(ax: Double, ay: Double, az: Double, rotX: Double = 0) -> Double {
        switch self {
        case .verticalPress:
            return ay + az * 0.6
        case .horizontalPull:
            return az + ax * 0.5
        case .curlArc:
            return rotX * 0.25 + ay * 0.7
        case .lowerBody:
            return ay * 0.9 + az * 0.3
        }
    }
}

public struct RepCadenceSnapshot: Sendable, Equatable {
    public let repCount: Int
    public let lastEccentricSec: Double
    public let lastConcentricSec: Double
    public let avgEccentricSec: Double
    public let avgConcentricSec: Double
    public let velocityLossPercent: Double
    public let fatigueHintTR: String?

    public init(
        repCount: Int = 0,
        lastEccentricSec: Double = 0,
        lastConcentricSec: Double = 0,
        avgEccentricSec: Double = 0,
        avgConcentricSec: Double = 0,
        velocityLossPercent: Double = 0,
        fatigueHintTR: String? = nil
    ) {
        self.repCount = repCount
        self.lastEccentricSec = lastEccentricSec
        self.lastConcentricSec = lastConcentricSec
        self.avgEccentricSec = avgEccentricSec
        self.avgConcentricSec = avgConcentricSec
        self.velocityLossPercent = velocityLossPercent
        self.fatigueHintTR = fatigueHintTR
    }
}

/// Pure-Swift CoreMotion wrist accelerometer rep & tempo detector (50 Hz compatible).
/// Uses an exponential low-pass filter (alpha = 0.22) and hysteresis peak/trough detection.
public final class RepCadenceAnalyzer: @unchecked Sendable {
    private enum Phase {
        case neutral
        case eccentric
        case concentric
    }

    private let alpha = 0.22
    private var upperThreshold: Double
    private var lowerThreshold: Double
    private var minRepDurationSec: TimeInterval

    private var filteredValue: Double?
    private var phase: Phase = .neutral
    private var phaseStartTime: TimeInterval = 0
    private var lastRepEndTime: TimeInterval = -10

    private var eccentricSamples: [Double] = []
    private var concentricSamples: [Double] = []
    private var baselineConcentricSec: Double?

    public init(
        upperThreshold: Double = 0.18,
        lowerThreshold: Double = -0.16,
        minRepDurationSec: TimeInterval = 0.7
    ) {
        self.upperThreshold = upperThreshold
        self.lowerThreshold = lowerThreshold
        self.minRepDurationSec = minRepDurationSec
    }

    public convenience init(profile: ExerciseMotionProfile) {
        self.init(
            upperThreshold: profile.upperThreshold,
            lowerThreshold: profile.lowerThreshold,
            minRepDurationSec: profile.minRepDurationSec
        )
    }

    public func configure(profile: ExerciseMotionProfile) {
        self.upperThreshold = profile.upperThreshold
        self.lowerThreshold = profile.lowerThreshold
        self.minRepDurationSec = profile.minRepDurationSec
        reset()
    }

    public func reset() {
        filteredValue = nil
        phase = .neutral
        phaseStartTime = 0
        lastRepEndTime = -10
        eccentricSamples.removeAll()
        concentricSamples.removeAll()
        baselineConcentricSec = nil
    }

    /// Feed a linear acceleration magnitude sample (gravity-removed, centered around 0 g).
    @discardableResult
    public func feedSample(magnitude: Double, timestamp: TimeInterval) -> RepCadenceSnapshot {
        let smoothed: Double
        if let prev = filteredValue {
            smoothed = alpha * magnitude + (1.0 - alpha) * prev
        } else {
            smoothed = magnitude
        }
        filteredValue = smoothed

        switch phase {
        case .neutral:
            if smoothed <= lowerThreshold {
                phase = .eccentric
                phaseStartTime = timestamp
            }
        case .eccentric:
            if smoothed >= upperThreshold {
                let eccDur = max(0.25, timestamp - phaseStartTime)
                eccentricSamples.append(eccDur)
                phase = .concentric
                phaseStartTime = timestamp
            }
        case .concentric:
            if smoothed <= lowerThreshold && (timestamp - lastRepEndTime) >= minRepDurationSec {
                let concDur = max(0.25, timestamp - phaseStartTime)
                concentricSamples.append(concDur)
                if concentricSamples.count <= 2 {
                    baselineConcentricSec = concentricSamples.reduce(0, +) / Double(concentricSamples.count)
                }
                lastRepEndTime = timestamp
                phase = .eccentric
                phaseStartTime = timestamp
            }
        }

        return snapshot()
    }

    public func snapshot() -> RepCadenceSnapshot {
        let count = concentricSamples.count
        let lastEcc = eccentricSamples.last ?? 0
        let lastConc = concentricSamples.last ?? 0
        let avgEcc = eccentricSamples.isEmpty ? 0 : eccentricSamples.reduce(0, +) / Double(eccentricSamples.count)
        let avgConc = concentricSamples.isEmpty ? 0 : concentricSamples.reduce(0, +) / Double(concentricSamples.count)

        var lossPct = 0.0
        var hint: String? = nil
        if let base = baselineConcentricSec, base > 0, lastConc > base, count >= 4 {
            // Slower concentric implies velocity loss
            let baseVel = 1.0 / base
            let curVel = 1.0 / lastConc
            lossPct = max(0, min(100, ((baseVel - curVel) / baseVel) * 100.0))
            if lossPct >= 20 {
                hint = "Hız kaybı %\(Int(lossPct.rounded())) · RPE 8.5–9 yaklaşıyor"
            }
        }

        return RepCadenceSnapshot(
            repCount: count,
            lastEccentricSec: (lastEcc * 10).rounded() / 10,
            lastConcentricSec: (lastConc * 10).rounded() / 10,
            avgEccentricSec: (avgEcc * 10).rounded() / 10,
            avgConcentricSec: (avgConc * 10).rounded() / 10,
            velocityLossPercent: (lossPct * 10).rounded() / 10,
            fatigueHintTR: hint
        )
    }
}
