import Foundation

public enum JointGuard: String, Codable, CaseIterable, Identifiable, Sendable {
    case shoulder = "shoulder"
    case lowerBack = "lower_back"
    case knee = "knee"
    case wristElbow = "wrist_elbow"

    public var id: String { rawValue }

    public var labelTR: String {
        switch self {
        case .shoulder: return "Omuz Koruma"
        case .lowerBack: return "Bel Koruma"
        case .knee: return "Diz Koruma"
        case .wristElbow: return "Bilek / Dirsek"
        }
    }

    public var shortLabelTR: String {
        switch self {
        case .shoulder: return "Omuz"
        case .lowerBack: return "Bel"
        case .knee: return "Diz"
        case .wristElbow: return "Bilek/Dirsek"
        }
    }
}

public enum JointGuardEngine {
    public static func flaggedJoints(for exercise: Exercise) -> [JointGuard] {
        let id = exercise.id.lowercased()
        var flags: [JointGuard] = []

        // Rehab-friendly exceptions
        let isShoulderRehab = id.contains("face-pull") || id.contains("external-rotation") || id.contains("dead-bug")
        if !isShoulderRehab && (
            id.contains("overhead") || id.contains("shoulder-press") || id.contains("dip")
            || id.contains("bench-press") || id.contains("incline-") || id.contains("upright")
            || id.contains("lateral-raise")
        ) {
            flags.append(.shoulder)
        }

        if id.contains("deadlift") || id.contains("back-squat") || id.contains("bent-over")
            || id.contains("good-morning") || id.contains("back-extension")
            || id.contains("hyperextension") || id.contains("barbell-row")
        {
            flags.append(.lowerBack)
        }

        if id.contains("squat") || id.contains("lunge") || id.contains("split-squat")
            || id.contains("leg-extension") || id.contains("leg-press")
            || id.contains("step-up") || id.contains("jump")
        {
            flags.append(.knee)
        }

        if id.contains("skullcrusher") || id.contains("ez-bar-curl") || id.contains("barbell-curl")
            || id.contains("overhead-extension") || id.contains("push-up")
            || id.contains("dip") || id.contains("barbell-bench")
        {
            flags.append(.wristElbow)
        }

        return flags
    }

    public static func isJointSafe(_ exercise: Exercise, activeGuards: Set<JointGuard>) -> Bool {
        guard !activeGuards.isEmpty else { return true }
        return flaggedJoints(for: exercise).allSatisfy { !activeGuards.contains($0) }
    }

    public static func cautionReasonTR(for exercise: Exercise, activeGuards: Set<JointGuard>) -> String? {
        guard !activeGuards.isEmpty else { return nil }
        let hits = flaggedJoints(for: exercise).filter { activeGuards.contains($0) }
        guard !hits.isEmpty else { return nil }
        let names = hits.map(\.labelTR).joined(separator: ", ")
        return "\(names) aktif: bu hareket hassas ekleme yüksek yük bindirir."
    }
}

public enum BLEHeartRateParser {
    /// Parses standard Bluetooth SIG Heart Rate Measurement characteristic (UUID 0x2A37).
    public static func parseHeartRateMeasurement(_ bytes: [UInt8]) -> Int? {
        guard bytes.count >= 2 else { return nil }
        let is16Bit = (bytes[0] & 0x01) != 0
        let bpm: Int
        if is16Bit {
            guard bytes.count >= 3 else { return nil }
            bpm = Int(UInt16(bytes[1]) | (UInt16(bytes[2]) << 8))
        } else {
            bpm = Int(bytes[1])
        }
        guard (30...240).contains(bpm) else { return nil }
        return bpm
    }
}

public struct DemirFitUniversalBackup: Codable, Sendable {
    public var schemaVersion: String
    public var exportedAt: Date
    public var platform: String
    public var activeGymId: String
    public var savedGyms: [GymFacility]
    public var sessions: [WorkoutSession]
    public var measurements: [BodyMeasurement]
    public var waterByDate: [String: Int]
    public var exerciseNotes: [String: String]
    public var bloodPressureLogs: [BloodPressureLog]
    public var swimLogs: [SwimSessionLog]
    public var checkIns: [GymCheckIn]
    public var jointGuards: [JointGuard]
    public var wearableMode: WearableMode?

    public init(
        schemaVersion: String = "demirfit-universal-v1",
        exportedAt: Date = Date(),
        platform: String = "ios",
        activeGymId: String,
        savedGyms: [GymFacility],
        sessions: [WorkoutSession],
        measurements: [BodyMeasurement],
        waterByDate: [String: Int],
        exerciseNotes: [String: String],
        bloodPressureLogs: [BloodPressureLog],
        swimLogs: [SwimSessionLog],
        checkIns: [GymCheckIn],
        jointGuards: [JointGuard],
        wearableMode: WearableMode? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.platform = platform
        self.activeGymId = activeGymId
        self.savedGyms = savedGyms
        self.sessions = sessions
        self.measurements = measurements
        self.waterByDate = waterByDate
        self.exerciseNotes = exerciseNotes
        self.bloodPressureLogs = bloodPressureLogs
        self.swimLogs = swimLogs
        self.checkIns = checkIns
        self.jointGuards = jointGuards
        self.wearableMode = wearableMode
    }

    public static func encodeISO8601(_ backup: DemirFitUniversalBackup) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .custom { date, enc in
            let fmt = ISO8601DateFormatter()
            fmt.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            var container = enc.singleValueContainer()
            try container.encode(fmt.string(from: date))
        }
        return try? encoder.encode(backup)
    }

    public static func decodeISO8601(_ data: Data) -> DemirFitUniversalBackup? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { dec in
            let container = try dec.singleValueContainer()
            let str = try container.decode(String.self)
            let frac = ISO8601DateFormatter()
            frac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let d = frac.date(from: str) { return d }
            let basic = ISO8601DateFormatter()
            basic.formatOptions = [.withInternetDateTime]
            if let d = basic.date(from: str) { return d }
            let ymd = DateFormatter()
            ymd.locale = Locale(identifier: "en_US_POSIX")
            ymd.dateFormat = "yyyy-MM-dd"
            if let d = ymd.date(from: str) { return d }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO8601 date: \(str)")
        }
        guard let decoded = try? decoder.decode(DemirFitUniversalBackup.self, from: data),
              decoded.schemaVersion == "demirfit-universal-v1" else {
            return nil
        }
        return decoded
    }
}
