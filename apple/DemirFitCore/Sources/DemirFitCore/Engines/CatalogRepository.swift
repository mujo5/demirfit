import Foundation

public final class CatalogRepository: @unchecked Sendable {
    public static let shared = CatalogRepository()

    public let equipment: [EquipmentItem]
    public let exercises: [Exercise]
    public let gyms: [GymFacility]
    public let programs: [Program]
    public let warmups: [WarmupRoutine]
    public let cooldowns: [CooldownRoutine]

    public let equipmentById: [String: EquipmentItem]
    public let exerciseById: [String: Exercise]
    public let gymById: [String: GymFacility]
    public let warmupById: [String: WarmupRoutine]
    public let cooldownById: [String: CooldownRoutine]

    public init(bundle: Bundle? = nil) {
        let targetBundle = bundle ?? Bundle.module
        let decoder = JSONDecoder()

        do {
            self.equipment = try Self.load([EquipmentItem].self, name: "equipment", bundle: targetBundle, decoder: decoder)
            self.exercises = try Self.load([Exercise].self, name: "exercises", bundle: targetBundle, decoder: decoder)
            self.gyms = try Self.load([GymFacility].self, name: "gyms", bundle: targetBundle, decoder: decoder)
            self.programs = try Self.load([Program].self, name: "programs", bundle: targetBundle, decoder: decoder)
            let wc = try Self.load(WarmupsCooldownsBundle.self, name: "warmups_cooldowns", bundle: targetBundle, decoder: decoder)
            self.warmups = wc.warmups
            self.cooldowns = wc.cooldowns
        } catch {
            fatalError("DemirFitCore catalog JSON yüklenemedi: \(error)")
        }

        self.equipmentById = Dictionary(uniqueKeysWithValues: equipment.map { ($0.id, $0) })
        self.exerciseById = Dictionary(uniqueKeysWithValues: exercises.map { ($0.id, $0) })
        self.gymById = Dictionary(uniqueKeysWithValues: gyms.map { ($0.id, $0) })
        self.warmupById = Dictionary(uniqueKeysWithValues: warmups.map { ($0.id, $0) })
        self.cooldownById = Dictionary(uniqueKeysWithValues: cooldowns.map { ($0.id, $0) })
    }

    private static func load<T: Decodable>(
        _ type: T.Type,
        name: String,
        bundle: Bundle,
        decoder: JSONDecoder
    ) throws -> T {
        guard let url = bundle.url(forResource: name, withExtension: "json") else {
            throw NSError(domain: "DemirFitCore", code: 404, userInfo: [NSLocalizedDescriptionKey: "\(name).json bulunamadı"])
        }
        let data = try Data(contentsOf: url)
        return try decoder.decode(T.self, from: data)
    }
}
