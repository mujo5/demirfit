import DemirFitCore
import Foundation
import HealthKit

@MainActor
public final class HealthKitManager: ObservableObject {
    public static let shared = HealthKitManager()
    private let store = HKHealthStore()

    @Published public var isAuthorized = false
    @Published public var latestHeartRate: Int?
    @Published public var latestBodyWeightKg: Double?
    @Published public var latestBloodPressure: (systolic: Int, diastolic: Int)?
    @Published public var latestVO2Max: Double?
    @Published public var latestHrvMs: Double?
    @Published public var latestRestingHrBpm: Double?
    @Published public var latestSleepHours: Double?

    public var isAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    public func requestAuthorization() async {
        guard isAvailable else { return }

        let readTypes: Set<HKObjectType> = [
            HKObjectType.quantityType(forIdentifier: .heartRate)!,
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.quantityType(forIdentifier: .bodyMass)!,
            HKObjectType.quantityType(forIdentifier: .bloodPressureSystolic)!,
            HKObjectType.quantityType(forIdentifier: .bloodPressureDiastolic)!,
            HKObjectType.quantityType(forIdentifier: .vo2Max)!,
            HKObjectType.quantityType(forIdentifier: .heartRateRecoveryOneMinute)!,
            HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN)!,
            HKObjectType.quantityType(forIdentifier: .restingHeartRate)!,
            HKObjectType.quantityType(forIdentifier: .distanceSwimming)!,
            HKObjectType.quantityType(forIdentifier: .swimmingStrokeCount)!,
            HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!,
            HKObjectType.workoutType()
        ]
        let shareTypes: Set<HKSampleType> = [
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.quantityType(forIdentifier: .bodyMass)!,
            HKObjectType.quantityType(forIdentifier: .bloodPressureSystolic)!,
            HKObjectType.quantityType(forIdentifier: .bloodPressureDiastolic)!,
            HKObjectType.workoutType()
        ]

        do {
            try await store.requestAuthorization(toShare: shareTypes, read: readTypes)
            isAuthorized = true
            await fetchLatestBodyWeight()
            await fetchLatestBloodPressure()
            await fetchLatestVO2Max()
            await fetchMorningReadinessMetrics()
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

    public func saveBloodPressure(systolic: Int, diastolic: Int, date: Date = Date()) async throws {
        guard isAvailable,
              let sysType = HKQuantityType.quantityType(forIdentifier: .bloodPressureSystolic),
              let diaType = HKQuantityType.quantityType(forIdentifier: .bloodPressureDiastolic),
              let corrType = HKCorrelationType.correlationType(forIdentifier: .bloodPressure) else { return }
        let mmHg = HKUnit.millimeterOfMercury()
        let sysSample = HKQuantitySample(type: sysType, quantity: HKQuantity(unit: mmHg, doubleValue: Double(systolic)), start: date, end: date)
        let diaSample = HKQuantitySample(type: diaType, quantity: HKQuantity(unit: mmHg, doubleValue: Double(diastolic)), start: date, end: date)
        let correlation = HKCorrelation(type: corrType, start: date, end: date, objects: Set([sysSample, diaSample]))
        try await store.save(correlation)
        latestBloodPressure = (systolic, diastolic)
    }

    public func fetchLatestBloodPressure() async {
        guard isAvailable,
              let corrType = HKCorrelationType.correlationType(forIdentifier: .bloodPressure),
              let sysType = HKQuantityType.quantityType(forIdentifier: .bloodPressureSystolic),
              let diaType = HKQuantityType.quantityType(forIdentifier: .bloodPressureDiastolic) else { return }
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: corrType, predicate: nil, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                let corr = samples?.first as? HKCorrelation
                let mmHg = HKUnit.millimeterOfMercury()
                let sys = (corr?.objects(for: sysType).first as? HKQuantitySample)?.quantity.doubleValue(for: mmHg)
                let dia = (corr?.objects(for: diaType).first as? HKQuantitySample)?.quantity.doubleValue(for: mmHg)
                Task { @MainActor in
                    if let sys, let dia {
                        self.latestBloodPressure = (Int(sys.rounded()), Int(dia.rounded()))
                    }
                    continuation.resume()
                }
            }
            store.execute(query)
        }
    }

    public func fetchLatestVO2Max() async {
        guard isAvailable, let type = HKQuantityType.quantityType(forIdentifier: .vo2Max) else { return }
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        let unit = HKUnit.literUnit(with: .milli).unitDivided(by: .gramUnit(with: .kilo)).unitDivided(by: .minute())
        await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: nil, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                let val = (samples?.first as? HKQuantitySample)?.quantity.doubleValue(for: unit)
                Task { @MainActor in
                    self.latestVO2Max = val
                    continuation.resume()
                }
            }
            store.execute(query)
        }
    }

    public func fetchMorningReadinessMetrics() async {
        guard isAvailable else { return }
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)

        if let hrvType = HKQuantityType.quantityType(forIdentifier: .heartRateVariabilitySDNN) {
            await withCheckedContinuation { continuation in
                let query = HKSampleQuery(sampleType: hrvType, predicate: nil, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                    let val = (samples?.first as? HKQuantitySample)?.quantity.doubleValue(for: HKUnit.secondUnit(with: .milli))
                    Task { @MainActor in
                        if let val, val > 0 { self.latestHrvMs = val }
                        continuation.resume()
                    }
                }
                store.execute(query)
            }
        }

        if let rhrType = HKQuantityType.quantityType(forIdentifier: .restingHeartRate) {
            let bpmUnit = HKUnit.count().unitDivided(by: .minute())
            await withCheckedContinuation { continuation in
                let query = HKSampleQuery(sampleType: rhrType, predicate: nil, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                    let val = (samples?.first as? HKQuantitySample)?.quantity.doubleValue(for: bpmUnit)
                    Task { @MainActor in
                        if let val, val > 0 { self.latestRestingHrBpm = val }
                        continuation.resume()
                    }
                }
                store.execute(query)
            }
        }

        if let sleepType = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) {
            let start = Date().addingTimeInterval(-24 * 3600)
            let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictEndDate)
            await withCheckedContinuation { continuation in
                let query = HKSampleQuery(sampleType: sleepType, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, samples, _ in
                    let asleepValues: Set<Int> = [
                        HKCategoryValueSleepAnalysis.asleepCore.rawValue,
                        HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
                        HKCategoryValueSleepAnalysis.asleepREM.rawValue,
                        HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue
                    ]
                    let totalSeconds = (samples as? [HKCategorySample] ?? [])
                        .filter { asleepValues.contains($0.value) }
                        .reduce(0.0) { $0 + max(0, $1.endDate.timeIntervalSince($1.startDate)) }
                    let hours = min(14.0, totalSeconds / 3600.0)
                    Task { @MainActor in
                        if hours > 0.25 { self.latestSleepHours = (hours * 10).rounded() / 10 }
                        continuation.resume()
                    }
                }
                store.execute(query)
            }
        }
    }

    public func fetchRecentSwimWorkouts(limit: Int = 20) async -> [SwimSessionLog] {
        guard isAvailable else { return [] }
        let start = Date().addingTimeInterval(-60 * 86_400)
        let datePred = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let swimPred = HKQuery.predicateForWorkouts(with: .swimming)
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [datePred, swimPred])
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: .workoutType(), predicate: predicate, limit: limit, sortDescriptors: [sort]) { _, samples, _ in
                let workouts = (samples as? [HKWorkout]) ?? []
                let logs: [SwimSessionLog] = workouts.compactMap { w in
                    var distMeters = 0.0
                    if let dType = HKQuantityType.quantityType(forIdentifier: .distanceSwimming),
                       let sum = w.statistics(for: dType)?.sumQuantity()?.doubleValue(for: .meter()) {
                        distMeters = sum
                    } else if let total = w.totalDistance?.doubleValue(for: .meter()) {
                        distMeters = total
                    }
                    guard distMeters > 0 else { return nil }

                    var strokes: Int? = nil
                    if let sType = HKQuantityType.quantityType(forIdentifier: .swimmingStrokeCount),
                       let sum = w.statistics(for: sType)?.sumQuantity()?.doubleValue(for: .count()),
                       sum > 0 {
                        strokes = Int(sum.rounded())
                    }

                    var cals = 0
                    if let eType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned),
                       let sum = w.statistics(for: eType)?.sumQuantity()?.doubleValue(for: .kilocalorie()) {
                        cals = Int(sum.rounded())
                    }

                    var avgHr: Int? = nil
                    if let hrType = HKQuantityType.quantityType(forIdentifier: .heartRate),
                       let avg = w.statistics(for: hrType)?.averageQuantity()?.doubleValue(for: HKUnit.count().unitDivided(by: .minute())) {
                        avgHr = Int(avg.rounded())
                    }

                    let lapMeters = (w.metadata?[HKMetadataKeyLapLength] as? HKQuantity)?.doubleValue(for: .meter()) ?? 25.0
                    let poolLen = SwimPoolLength.from(meters: lapMeters)
                    let durSec = max(1, Int(w.duration.rounded()))
                    let detail = SwimEngine.analyzeSession(
                        distanceMeters: Int(distMeters.rounded()),
                        totalSeconds: durSec,
                        restSeconds: 0,
                        poolLength: poolLen,
                        strokeCount: strokes
                    )

                    return SwimSessionLog(
                        date: w.startDate,
                        poolLength: poolLen,
                        stroke: .freestyle,
                        distanceMeters: detail.meters,
                        durationSeconds: durSec,
                        restSeconds: 0,
                        strokeCount: strokes,
                        calories: max(cals, Int((Double(detail.meters) * 0.22).rounded())),
                        avgHeartRate: avgHr,
                        swolfScore: detail.swolfScore,
                        dpsMeters: detail.dpsMeters,
                        pacePer100mSec: detail.movingPacePer100mSec,
                        source: "healthkit",
                        healthKitUUID: w.uuid.uuidString
                    )
                }
                Task { @MainActor in
                    continuation.resume(returning: logs)
                }
            }
            store.execute(query)
        }
    }
}
