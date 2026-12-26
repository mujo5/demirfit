import Foundation

public enum BiologicalSex: String, Codable, Sendable, CaseIterable {
    case male
    case female
}

public enum ActivityLevel: String, Codable, Sendable, CaseIterable {
    case sedentary
    case light
    case moderate
    case active
    case athlete

    public var multiplier: Double {
        switch self {
        case .sedentary: return 1.2
        case .light: return 1.375
        case .moderate: return 1.55
        case .active: return 1.725
        case .athlete: return 1.9
        }
    }
}

public enum NutritionGoal: String, Codable, Sendable, CaseIterable {
    case cut
    case maintain
    case bulk
}

public struct UserBiometrics: Codable, Sendable, Equatable {
    public var sex: BiologicalSex
    public var age: Int
    public var heightCm: Double
    public var weightKg: Double
    public var activity: ActivityLevel
    public var goal: NutritionGoal

    public init(
        sex: BiologicalSex = .male,
        age: Int = 29,
        heightCm: Double = 178,
        weightKg: Double = 80,
        activity: ActivityLevel = .moderate,
        goal: NutritionGoal = .cut
    ) {
        self.sex = sex
        self.age = age
        self.heightCm = heightCm
        self.weightKg = weightKg
        self.activity = activity
        self.goal = goal
    }
}

public struct TDEEResult: Sendable, Equatable {
    public let bmr: Int
    public let tdee: Int
    public let targets: DailyNutritionTargets
}

public enum TDEEEngine {
    public static func calculate(_ bio: UserBiometrics) -> TDEEResult {
        let w = max(30, bio.weightKg)
        let h = max(120, bio.heightCm)
        let a = Double(max(14, bio.age))
        let base = 10.0 * w + 6.25 * h - 5.0 * a
        let bmr = Int((bio.sex == .male ? base + 5.0 : base - 161.0).rounded())
        let tdee = Int((Double(bmr) * bio.activity.multiplier).rounded())

        let targetCalories: Int
        let proteinPerKg: Double
        switch bio.goal {
        case .cut:
            targetCalories = max(1300, tdee - 400)
            proteinPerKg = 2.2
        case .maintain:
            targetCalories = tdee
            proteinPerKg = 2.0
        case .bulk:
            targetCalories = tdee + 250
            proteinPerKg = 2.0
        }

        let proteinG = Int((w * proteinPerKg).rounded())
        let fatG = Int(((Double(targetCalories) * 0.25) / 9.0).rounded())
        let remaining = max(0, targetCalories - proteinG * 4 - fatG * 9)
        let carbsG = Int((Double(remaining) / 4.0).rounded())
        let waterMl = Int(((w * 38.0) / 50.0).rounded()) * 50

        return TDEEResult(
            bmr: bmr,
            tdee: tdee,
            targets: DailyNutritionTargets(
                calories: targetCalories,
                proteinG: proteinG,
                carbsG: carbsG,
                fatG: fatG,
                waterMl: waterMl
            )
        )
    }
}
