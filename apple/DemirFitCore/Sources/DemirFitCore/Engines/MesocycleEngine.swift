import Foundation

public struct MesocycleState: Codable, Sendable, Equatable {
    public var name: String
    public var totalWeeks: Int
    public var currentWeek: Int
    public var isDeloadActive: Bool

    public init(name: String = "Blok 1", totalWeeks: Int = 5, currentWeek: Int = 1, isDeloadActive: Bool = false) {
        self.name = name
        self.totalWeeks = totalWeeks
        self.currentWeek = currentWeek
        self.isDeloadActive = isDeloadActive
    }
}

public struct MesocyclePrescription: Sendable, Equatable {
    public let phaseLabelTR: String
    public let targetRpe: Double
    public let setMultiplier: Double
    public let weightMultiplier: Double
    public let noteTR: String
}

public enum MesocycleEngine {
    public static func prescription(for state: MesocycleState) -> MesocyclePrescription {
        if state.isDeloadActive || state.currentWeek >= state.totalWeeks {
            return MesocyclePrescription(
                phaseLabelTR: "Deload (Aktif Toparlanma)",
                targetRpe: 6.5,
                setMultiplier: 0.55,
                weightMultiplier: 0.85,
                noteTR: "Ağırlıkları %85 seviyesinde tut, set sayısını azalt."
            )
        }
        if state.currentWeek == 1 {
            return MesocyclePrescription(
                phaseLabelTR: "Giriş & Teknik",
                targetRpe: 7.5,
                setMultiplier: 0.9,
                weightMultiplier: 1.0,
                noteTR: "2–3 tekrar cepte bırak ve formu sabitle."
            )
        }
        if state.currentWeek == state.totalWeeks - 1 {
            return MesocyclePrescription(
                phaseLabelTR: "Zirve Yükleme",
                targetRpe: 9.0,
                setMultiplier: 1.15,
                weightMultiplier: 1.0,
                noteTR: "Blok sonu zirve haftası; ardından deload gelecek."
            )
        }
        return MesocyclePrescription(
            phaseLabelTR: "Birikim (Progresif)",
            targetRpe: 8.5,
            setMultiplier: 1.0,
            weightMultiplier: 1.0,
            noteTR: "Her seansta +1 tekrar veya +2,5 kg hedefle."
        )
    }

    public static func shouldRecommendDeload(sessions: [WorkoutSession]) -> Bool {
        let recent = sessions.filter { $0.endedAt != nil }.sorted { $0.startedAt > $1.startedAt }.prefix(4)
        guard recent.count >= 3 else { return false }
        var rpes: [Double] = []
        for s in recent {
            for ex in s.exercises {
                for st in ex.sets where st.completed && st.type != .warmup {
                    if let r = st.rpe { rpes.append(r) }
                }
            }
        }
        guard rpes.count >= 6 else { return false }
        let avg = rpes.reduce(0, +) / Double(rpes.count)
        return avg >= 9.1
    }
}
