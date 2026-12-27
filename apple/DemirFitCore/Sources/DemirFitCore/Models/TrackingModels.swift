import Foundation

public enum SetType: String, Codable, Sendable, CaseIterable {
    case normal = "N"
    case warmup = "W"
    case drop = "D"
    case superset = "SS"
    case failure = "F"

    public var labelTR: String {
        switch self {
        case .normal: return "Normal"
        case .warmup: return "Isınma"
        case .drop: return "Drop Set"
        case .superset: return "Süperset"
        case .failure: return "Tükeniş"
        }
    }
}

public struct WorkoutSetLog: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var type: SetType
    public var weight: Double
    public var reps: Int
    public var rpe: Double?
    public var completed: Bool

    public init(
        id: String = UUID().uuidString,
        type: SetType = .normal,
        weight: Double,
        reps: Int,
        rpe: Double? = nil,
        completed: Bool = false
    ) {
        self.id = id
        self.type = type
        self.weight = weight
        self.reps = reps
        self.rpe = rpe
        self.completed = completed
    }
}

public struct ExerciseLog: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var exerciseId: String
    public var targetReps: String
    public var targetRpe: Double?
    public var restSeconds: Int
    public var supersetGroup: String?
    public var sets: [WorkoutSetLog]

    public init(
        id: String = UUID().uuidString,
        exerciseId: String,
        targetReps: String,
        targetRpe: Double? = nil,
        restSeconds: Int,
        supersetGroup: String? = nil,
        sets: [WorkoutSetLog]
    ) {
        self.id = id
        self.exerciseId = exerciseId
        self.targetReps = targetReps
        self.targetRpe = targetRpe
        self.restSeconds = restSeconds
        self.supersetGroup = supersetGroup
        self.sets = sets
    }
}

public struct WorkoutSession: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var programId: String?
    public var dayId: String?
    public var name: String
    public var startedAt: Date
    public var endedAt: Date?
    public var durationSeconds: Int
    public var estimatedCalories: Int
    public var avgHeartRate: Int?
    public var warmupId: String?
    public var cooldownId: String?
    public var exercises: [ExerciseLog]

    public init(
        id: String = UUID().uuidString,
        programId: String? = nil,
        dayId: String? = nil,
        name: String,
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        durationSeconds: Int = 0,
        estimatedCalories: Int = 0,
        avgHeartRate: Int? = nil,
        warmupId: String? = nil,
        cooldownId: String? = nil,
        exercises: [ExerciseLog]
    ) {
        self.id = id
        self.programId = programId
        self.dayId = dayId
        self.name = name
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.durationSeconds = durationSeconds
        self.estimatedCalories = estimatedCalories
        self.avgHeartRate = avgHeartRate
        self.warmupId = warmupId
        self.cooldownId = cooldownId
        self.exercises = exercises
    }

    public var totalTonnageKg: Double {
        exercises.reduce(0.0) { total, ex in
            total + ex.sets.filter { $0.completed && $0.type != .warmup }.reduce(0.0) { $0 + $1.weight * Double($1.reps) }
        }
    }
}

public struct BodyMeasurement: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var date: Date
    public var weightKg: Double
    public var bodyFatPercent: Double?
    public var chestCm: Double?
    public var waistCm: Double?
    public var armCm: Double?
    public var thighCm: Double?
    public var shoulderCm: Double?

    public init(
        id: String = UUID().uuidString,
        date: Date = Date(),
        weightKg: Double,
        bodyFatPercent: Double? = nil,
        chestCm: Double? = nil,
        waistCm: Double? = nil,
        armCm: Double? = nil,
        thighCm: Double? = nil,
        shoulderCm: Double? = nil
    ) {
        self.id = id
        self.date = date
        self.weightKg = weightKg
        self.bodyFatPercent = bodyFatPercent
        self.chestCm = chestCm
        self.waistCm = waistCm
        self.armCm = armCm
        self.thighCm = thighCm
        self.shoulderCm = shoulderCm
    }
}

public struct NutritionEntry: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var dateKey: String
    public var name: String
    public var calories: Int
    public var proteinG: Int
    public var carbsG: Int
    public var fatG: Int
    public var timeString: String

    public init(
        id: String = UUID().uuidString,
        dateKey: String,
        name: String,
        calories: Int,
        proteinG: Int,
        carbsG: Int,
        fatG: Int,
        timeString: String
    ) {
        self.id = id
        self.dateKey = dateKey
        self.name = name
        self.calories = calories
        self.proteinG = proteinG
        self.carbsG = carbsG
        self.fatG = fatG
        self.timeString = timeString
    }
}

public struct DailyNutritionTargets: Codable, Hashable, Sendable {
    public var calories: Int
    public var proteinG: Int
    public var carbsG: Int
    public var fatG: Int
    public var waterMl: Int

    public init(calories: Int = 2550, proteinG: Int = 170, carbsG: Int = 260, fatG: Int = 75, waterMl: Int = 3000) {
        self.calories = calories
        self.proteinG = proteinG
        self.carbsG = carbsG
        self.fatG = fatG
        self.waterMl = waterMl
    }
}

public enum GymProfilePreset: String, Codable, Sendable {
    case commercial
    case medium
    case home
    case custom
}

public struct GymProfile: Codable, Hashable, Sendable {
    public var preset: GymProfilePreset
    public var name: String
    public var availableEquipmentIds: [String]

    public init(preset: GymProfilePreset, name: String, availableEquipmentIds: [String]) {
        self.preset = preset
        self.name = name
        self.availableEquipmentIds = availableEquipmentIds
    }
}

public enum WatchDeviceProfile: String, Codable, Sendable, CaseIterable {
    case appleWatchSE = "apple_watch_se"
    case appleWatchSeries = "apple_watch_series"
    case appleWatchUltra = "apple_watch_ultra"

    public var labelTR: String {
        switch self {
        case .appleWatchSE: return "Apple Watch SE"
        case .appleWatchSeries: return "Apple Watch Series"
        case .appleWatchUltra: return "Apple Watch Ultra"
        }
    }
}

public struct WatchLastPerformance: Codable, Sendable, Equatable {
    public var exerciseId: String
    public var weightKg: Double
    public var reps: Int
    public var rpe: Double?
    public var updatedAt: Date

    public init(exerciseId: String, weightKg: Double, reps: Int, rpe: Double? = nil, updatedAt: Date = Date()) {
        self.exerciseId = exerciseId
        self.weightKg = weightKg
        self.reps = reps
        self.rpe = rpe
        self.updatedAt = updatedAt
    }
}

public enum WatchWorkoutMode: String, Codable, Sendable, CaseIterable {
    case strength
    case berlikaSwim25m = "berlika_swim_25m"
    case saunaRecovery = "sauna_recovery"
    case cardioZone2 = "cardio_zone_2"
    case cooldownBreathing = "cooldown_breathing"

    public var labelTR: String {
        switch self {
        case .strength: return "Kuvvet"
        case .berlikaSwim25m: return "Havuz 25m"
        case .saunaRecovery: return "Sauna / Hamam"
        case .cardioZone2: return "Kardiyo Bölge 2"
        case .cooldownBreathing: return "Soğuma Nefesi"
        }
    }
}

/// Payload synchronized bidirectionally between iPhone and Apple Watch via WatchConnectivity.
public struct WatchSyncPayload: Codable, Sendable, Equatable {
    public var workoutId: String?
    public var workoutName: String
    public var currentExerciseId: String?
    public var currentExerciseName: String
    public var machineSetupSummary: String
    public var currentSetNumber: Int
    public var totalSetsInExercise: Int
    public var targetWeightKg: Double
    public var targetReps: Int
    public var restEndTimestamp: Date?
    public var heartRateBpm: Int?
    public var activeCaloriesKcal: Int?
    public var completedSetEvent: CompletedSetEvent?
    public var workoutMode: WatchWorkoutMode?
    public var detectedReps: Int?
    public var avgEccentricSec: Double?
    public var avgConcentricSec: Double?
    public var hrRecoveryDropBpm: Int?
    public var strainScore: Int?
    public var restReadinessTR: String?
    public var isStandaloneSession: Bool?
    public var deviceProfile: WatchDeviceProfile?
    public var lastPerformanceMap: [String: WatchLastPerformance]?
    public var swimDistanceMeters: Int?
    public var swimLapCount: Int?
    public var targetRpe: Double?

    public struct CompletedSetEvent: Codable, Sendable, Equatable {
        public var exerciseId: String
        public var setIndex: Int
        public var weightKg: Double
        public var reps: Int
        public var timestamp: Date

        public init(exerciseId: String, setIndex: Int, weightKg: Double, reps: Int, timestamp: Date = Date()) {
            self.exerciseId = exerciseId
            self.setIndex = setIndex
            self.weightKg = weightKg
            self.reps = reps
            self.timestamp = timestamp
        }
    }

    public init(
        workoutId: String? = nil,
        workoutName: String = "",
        currentExerciseId: String? = nil,
        currentExerciseName: String = "",
        machineSetupSummary: String = "",
        currentSetNumber: Int = 1,
        totalSetsInExercise: Int = 1,
        targetWeightKg: Double = 0,
        targetReps: Int = 0,
        restEndTimestamp: Date? = nil,
        heartRateBpm: Int? = nil,
        activeCaloriesKcal: Int? = nil,
        completedSetEvent: CompletedSetEvent? = nil,
        workoutMode: WatchWorkoutMode? = nil,
        detectedReps: Int? = nil,
        avgEccentricSec: Double? = nil,
        avgConcentricSec: Double? = nil,
        hrRecoveryDropBpm: Int? = nil,
        strainScore: Int? = nil,
        restReadinessTR: String? = nil,
        isStandaloneSession: Bool? = nil,
        deviceProfile: WatchDeviceProfile? = nil,
        lastPerformanceMap: [String: WatchLastPerformance]? = nil,
        swimDistanceMeters: Int? = nil,
        swimLapCount: Int? = nil,
        targetRpe: Double? = nil
    ) {
        self.workoutId = workoutId
        self.workoutName = workoutName
        self.currentExerciseId = currentExerciseId
        self.currentExerciseName = currentExerciseName
        self.machineSetupSummary = machineSetupSummary
        self.currentSetNumber = currentSetNumber
        self.totalSetsInExercise = totalSetsInExercise
        self.targetWeightKg = targetWeightKg
        self.targetReps = targetReps
        self.restEndTimestamp = restEndTimestamp
        self.heartRateBpm = heartRateBpm
        self.activeCaloriesKcal = activeCaloriesKcal
        self.completedSetEvent = completedSetEvent
        self.workoutMode = workoutMode
        self.detectedReps = detectedReps
        self.avgEccentricSec = avgEccentricSec
        self.avgConcentricSec = avgConcentricSec
        self.hrRecoveryDropBpm = hrRecoveryDropBpm
        self.strainScore = strainScore
        self.restReadinessTR = restReadinessTR
        self.isStandaloneSession = isStandaloneSession
        self.deviceProfile = deviceProfile
        self.lastPerformanceMap = lastPerformanceMap
        self.swimDistanceMeters = swimDistanceMeters
        self.swimLapCount = swimLapCount
        self.targetRpe = targetRpe
    }
}
