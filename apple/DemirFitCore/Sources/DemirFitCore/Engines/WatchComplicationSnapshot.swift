import Foundation

/// Shared complication data persisted via App Group (`group.com.demirfit.shared`).
/// Pure Foundation so DemirFitCore stays platform-independent.
public struct WatchComplicationSnapshot: Codable, Sendable, Equatable {
    public static let appGroupId = "group.com.demirfit.shared"
    public static let storageKey = "demirfit_watch_complication_snapshot_v1"

    public let gymName: String
    public let nextDayTitle: String
    public let weeklyWorkouts: Int
    public let readinessScore: Int?
    public let isClosedToday: Bool
    public let updatedAt: Date

    public init(
        gymName: String,
        nextDayTitle: String,
        weeklyWorkouts: Int,
        readinessScore: Int? = nil,
        isClosedToday: Bool = false,
        updatedAt: Date = Date()
    ) {
        self.gymName = gymName
        self.nextDayTitle = nextDayTitle
        self.weeklyWorkouts = weeklyWorkouts
        self.readinessScore = readinessScore
        self.isClosedToday = isClosedToday
        self.updatedAt = updatedAt
    }

    public func save() {
        let defaults = UserDefaults(suiteName: Self.appGroupId) ?? .standard
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }

    public static func load() -> WatchComplicationSnapshot? {
        let defaults = UserDefaults(suiteName: Self.appGroupId) ?? .standard
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(WatchComplicationSnapshot.self, from: data) else {
            return nil
        }
        return decoded
    }
}
