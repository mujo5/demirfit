import Foundation
import HealthKit

@MainActor
public final class HealthKitManager: ObservableObject {
    public static let shared = HealthKitManager()
    private let store = HKHealthStore()

    @Published public var isAuthorized = false
    @Published public var latestHeartRate: Int?
    @Published public var latestBodyWeightKg: Double?

    public var isAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    public func requestAuthorization() async {
        guard isAvailable else { return }

        let readTypes: Set<HKObjectType> = [
            HKObjectType.quantityType(forIdentifier: .heartRate)!,
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.quantityType(forIdentifier: .bodyMass)!,
            HKObjectType.workoutType()
        ]
        let shareTypes: Set<HKSampleType> = [
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.quantityType(forIdentifier: .bodyMass)!,
            HKObjectType.workoutType()
        ]

        do {
            try await store.requestAuthorization(toShare: shareTypes, read: readTypes)
            isAuthorized = true
            await fetchLatestBodyWeight()
        } catch {
            isAuthorized = false
        }
    }

    public func saveStrengthWorkout(
        startDate: Date,
        endDate: Date,
        activeCaloriesKcal: Double
    ) async throws {
        guard isAvailable else { return }
        let config = HKWorkoutConfiguration()
        config.activityType = .traditionalStrengthTraining
        config.locationType = .indoor

        let builder = HKWorkoutBuilder(healthStore: store, configuration: config, device: .local())
        try await builder.beginCollection(at: startDate)

        if activeCaloriesKcal > 0, let energyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
            let energy = HKQuantity(unit: .kilocalorie(), doubleValue: activeCaloriesKcal)
            let sample = HKQuantitySample(type: energyType, quantity: energy, start: startDate, end: endDate)
            try await builder.addSamples([sample])
        }

        try await builder.endCollection(at: endDate)
        try await builder.finishWorkout()
    }

    public func saveBodyWeightKg(_ kg: Double, date: Date = Date()) async throws {
        guard isAvailable, let type = HKQuantityType.quantityType(forIdentifier: .bodyMass) else { return }
        let qty = HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kg)
        let sample = HKQuantitySample(type: type, quantity: qty, start: date, end: date)
        try await store.save(sample)
        latestBodyWeightKg = kg
    }

    public func fetchLatestBodyWeight() async {
        guard isAvailable, let type = HKQuantityType.quantityType(forIdentifier: .bodyMass) else { return }
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: nil, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                let value = (samples?.first as? HKQuantitySample)?
                    .quantity
                    .doubleValue(for: .gramUnit(with: .kilo))
                Task { @MainActor in
                    self.latestBodyWeightKg = value
                    continuation.resume()
                }
            }
            store.execute(query)
        }
    }
}
