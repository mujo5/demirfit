import Foundation

public struct AlternativeSuggestion: Sendable, Identifiable {
    public var id: String { exercise.id }
    public let exercise: Exercise
    public let reasonTR: String
    public let isAvailable: Bool
    public let score: Int
}

public enum EquipmentMatcherEngine {
    public static func presetProfile(_ preset: GymProfilePreset, catalog: CatalogRepository = .shared) -> GymProfile {
        switch preset {
        case .commercial:
            return GymProfile(
                preset: .commercial,
                name: "Tam Donanımlı Spor Salonu",
                availableEquipmentIds: catalog.equipment.filter(\.inCommercialGym).map(\.id)
            )
        case .medium:
            return GymProfile(
                preset: .medium,
                name: "Orta Boy / Site Salonu",
                availableEquipmentIds: catalog.equipment.filter(\.inMediumGym).map(\.id)
            )
        case .home, .custom:
            return GymProfile(
                preset: .home,
                name: "Ev & Minimal Ekipman",
                availableEquipmentIds: catalog.equipment.filter(\.inHomeMinimal).map(\.id)
            )
        }
    }

    public static func isAvailable(_ exercise: Exercise, profile: GymProfile) -> Bool {
        profile.availableEquipmentIds.contains(exercise.equipmentId)
    }

    public static func findAlternatives(
        for exercise: Exercise,
        profile: GymProfile,
        excludeIds: Set<String> = [],
        jointGuards: Set<JointGuard> = [],
        catalog: CatalogRepository = .shared,
        limit: Int = 6
    ) -> [AlternativeSuggestion] {
        let availableSet = Set(profile.availableEquipmentIds)
        var excluded = excludeIds
        excluded.insert(exercise.id)
        var seen = Set<String>()
        var results: [AlternativeSuggestion] = []

        for alt in exercise.alternatives {
            guard !excluded.contains(alt.exerciseId), !seen.contains(alt.exerciseId),
                  let candidate = catalog.exerciseById[alt.exerciseId] else { continue }
            let avail = availableSet.contains(candidate.equipmentId)
            let safe = JointGuardEngine.isJointSafe(candidate, activeGuards: jointGuards)
            let score = (avail ? 100 : 40) + ((avail && safe && !jointGuards.isEmpty) ? 35 : 0)
            let reason = safe || jointGuards.isEmpty ? alt.reason : "\(alt.reason) (Eklem uyarısı)"
            results.append(AlternativeSuggestion(
                exercise: candidate,
                reasonTR: reason,
                isAvailable: avail,
                score: score
            ))
            seen.insert(alt.exerciseId)
        }

        let primarySet = Set(exercise.primaryMuscles)
        let secondarySet = Set(exercise.secondaryMuscles)

        for candidate in catalog.exercises {
            guard !excluded.contains(candidate.id), !seen.contains(candidate.id) else { continue }
            let primaryMatches = candidate.primaryMuscles.filter { primarySet.contains($0) }.count
            guard primaryMatches > 0 else { continue }
            let secondaryMatches = candidate.secondaryMuscles.filter { secondarySet.contains($0) }.count
            let avail = availableSet.contains(candidate.equipmentId)
            let safe = JointGuardEngine.isJointSafe(candidate, activeGuards: jointGuards)
            let catBonus = candidate.category == exercise.category ? 8 : 0
            let safeBonus = (avail && safe && !jointGuards.isEmpty) ? 35 : 0
            let score = (avail ? 50 : 0) + safeBonus + primaryMatches * 20 + secondaryMatches * 5 + catBonus
            let baseReason = avail
                ? "Aynı ana kas grubunu hedefleyen ekipman-uyumlu alternatif."
                : "Aynı ana kas grubunu hedefler (profilde ekipmanı eksik)."

            results.append(AlternativeSuggestion(
                exercise: candidate,
                reasonTR: (safe || jointGuards.isEmpty) ? baseReason : "\(baseReason) (Eklem uyarısı)",
                isAvailable: avail,
                score: score
            ))
            seen.insert(candidate.id)
        }

        return Array(results.sorted { $0.score > $1.score }.prefix(limit))
    }
}
