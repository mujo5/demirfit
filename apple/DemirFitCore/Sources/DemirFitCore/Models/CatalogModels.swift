import Foundation

public enum EquipmentCategory: String, Codable, Sendable, CaseIterable {
    case machine
    case cable
    case freeWeight = "free_weight"
    case bodyweight
    case benchRack = "bench_rack"

    public var displayNameTR: String {
        switch self {
        case .machine: return "Makine"
        case .cable: return "Kablo"
        case .freeWeight: return "Serbest Ağırlık"
        case .bodyweight: return "Vücut Ağırlığı"
        case .benchRack: return "Sehpa & Rack"
        }
    }
}

public struct EquipmentItem: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let englishName: String
    public let category: EquipmentCategory
    public let icon: String
    public let description: String
    public let setupSummary: String
    public let inCommercialGym: Bool
    public let inMediumGym: Bool
    public let inHomeMinimal: Bool
}

public struct MachineSetup: Codable, Hashable, Sendable {
    public let seatHeight: String
    public let pinAndWeight: String
    public let gripAndStance: String
    public let bodyPosition: String
    public let safetyCheck: String
}

public struct CommonMistake: Codable, Hashable, Sendable {
    public let mistake: String
    public let fix: String
}

public struct AlternativeRef: Codable, Hashable, Sendable {
    public let exerciseId: String
    public let reason: String
}

public struct Exercise: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let englishName: String
    public let equipmentId: String
    public let secondaryEquipmentIds: [String]
    public let category: String
    public let difficulty: String
    public let primaryMuscles: [String]
    public let secondaryMuscles: [String]
    public let machineSetup: MachineSetup
    public let executionSteps: [String]
    public let breathing: String
    public let tempo: String
    public let tempoNote: String
    public let commonMistakes: [CommonMistake]
    public let proTips: [String]
    public let alternatives: [AlternativeRef]
    public let defaultRestSeconds: Int
    public let defaultSets: Int
    public let defaultRepRange: String
    public let animationType: String
}

public struct ProgramExercise: Codable, Hashable, Sendable {
    public let exerciseId: String
    public let targetSets: Int
    public let targetReps: String
    public let targetRpe: Double
    public let restSeconds: Int
    public let supersetGroup: String?
    public let note: String?
}

public struct ProgramDay: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let focus: String
    public let warmupId: String
    public let cooldownId: String
    public let estimatedMinutes: Int
    public let exercises: [ProgramExercise]
}

public struct Program: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let subtitle: String
    public let level: String
    public let daysPerWeek: Int
    public let equipmentHint: String
    public let days: [ProgramDay]
}

public struct WarmupDrill: Codable, Hashable, Sendable {
    public let name: String
    public let durationOrReps: String
    public let cue: String
}

public struct RampStep: Codable, Hashable, Sendable {
    public let percent: Int
    public let reps: String
    public let note: String
}

public struct WarmupRoutine: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let durationMinutes: Int
    public let description: String
    public let drills: [WarmupDrill]
    public let rampProtocol: [RampStep]
}

public struct StretchItem: Codable, Hashable, Sendable {
    public let name: String
    public let durationSeconds: Int
    public let targetMuscle: String
    public let cue: String
}

public struct CooldownRoutine: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let durationMinutes: Int
    public let stretches: [StretchItem]
}

public struct WarmupsCooldownsBundle: Codable, Sendable {
    public let warmups: [WarmupRoutine]
    public let cooldowns: [CooldownRoutine]
}

public struct GymFacility: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let city: String
    public let address: String
    public let phone: String
    public let sourceUrl: String
    public let hours: String
    public let closedDays: [String]
    public let equipmentBrand: String
    public let analysisSummary: String
    public let recoveryAmenities: [String]
    public let verifiedEquipmentIds: [String]
    public let unverifiedEquipmentIds: [String]
    public let availableEquipmentIds: [String]
    public let isCustom: Bool

    public init(
        id: String,
        name: String,
        city: String,
        address: String,
        phone: String,
        sourceUrl: String,
        hours: String,
        closedDays: [String],
        equipmentBrand: String,
        analysisSummary: String,
        recoveryAmenities: [String],
        verifiedEquipmentIds: [String],
        unverifiedEquipmentIds: [String],
        availableEquipmentIds: [String],
        isCustom: Bool
    ) {
        self.id = id
        self.name = name
        self.city = city
        self.address = address
        self.phone = phone
        self.sourceUrl = sourceUrl
        self.hours = hours
        self.closedDays = closedDays
        self.equipmentBrand = equipmentBrand
        self.analysisSummary = analysisSummary
        self.recoveryAmenities = recoveryAmenities
        self.verifiedEquipmentIds = verifiedEquipmentIds
        self.unverifiedEquipmentIds = unverifiedEquipmentIds
        self.availableEquipmentIds = availableEquipmentIds
        self.isCustom = isCustom
    }

    public func toGymProfile() -> GymProfile {
        GymProfile(preset: .custom, name: name, availableEquipmentIds: availableEquipmentIds)
    }
}

public enum MuscleCatalog {
    public static let labelsTR: [String: String] = [
        "chest": "Göğüs",
        "upper_chest": "Üst Göğüs",
        "lats": "Kanat (Lat)",
        "upper_back": "Üst Sırt",
        "front_delts": "Ön Omuz",
        "side_delts": "Yan Omuz",
        "rear_delts": "Arka Omuz",
        "biceps": "Biceps",
        "triceps": "Triceps",
        "forearms": "Ön Kol",
        "quads": "Ön Bacak",
        "hamstrings": "Arka Bacak",
        "glutes": "Kalça",
        "calves": "Baldır",
        "abs": "Karın",
        "obliques": "Yan Karın",
        "lower_back": "Alt Sırt"
    ]
}
