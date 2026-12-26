import Foundation
import HealthKit
import WatchKit

@MainActor
public final class WatchWorkoutManager: NSObject, ObservableObject {
    public static let shared = WatchWorkoutManager()

    private let healthStore = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var restTimer: Timer?

    @Published public var isRunning = false
    @Published public var heartRateBpm: Int = 0
    @Published public var activeCaloriesKcal: Int = 0
    @Published public var elapsedSeconds: Int = 0
    @Published public var restRemainingSeconds: Int = 0

    public var heartRateZone: Int {
        switch heartRateBpm {
        case ..<110: return 1
        case 110..<128: return 2
        case 128..<146: return 3
        case 146..<164: return 4
        default: return 5
        }
    }

    public func requestAuthorization() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let types: Set = [
            HKObjectType.workoutType(),
            HKObjectType.quantityType(forIdentifier: .heartRate)!,
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!
        ]
        try? await healthStore.requestAuthorization(toShare: types, read: types)
    }

    public func startStrengthSession() {
        guard HKHealthStore.isHealthDataAvailable(), !isRunning else { return }
        let config = HKWorkoutConfiguration()
        config.activityType = .traditionalStrengthTraining
        config.locationType = .indoor

        do {
            let newSession = try HKWorkoutSession(healthStore: healthStore, configuration: config)
            let newBuilder = newSession.associatedWorkoutBuilder()
            newBuilder.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: config)

            newSession.delegate = self
            newBuilder.delegate = self

            let startDate = Date()
            newSession.startActivity(with: startDate)
            newBuilder.beginCollection(withStart: startDate) { _, _ in }

            self.session = newSession
            self.builder = newBuilder
            self.isRunning = true
            WKInterfaceDevice.current().play(.start)
        } catch {
            // Ignore in unsupported environments
        }
    }

    public func endSession() {
        guard let session, let builder else { return }
        session.end()
        builder.endCollection(withEnd: Date()) { _, _ in
            builder.finishWorkout { _, _ in }
        }
        self.session = nil
        self.builder = nil
        self.isRunning = false
        cancelRestTimer()
        WKInterfaceDevice.current().play(.stop)
    }

    public func startRestCountdown(seconds: Int) {
        cancelRestTimer()
        restRemainingSeconds = max(15, seconds)
        WKInterfaceDevice.current().play(.success)

        restTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.restRemainingSeconds <= 1 {
                    self.cancelRestTimer()
                    self.restRemainingSeconds = 0
                    WKInterfaceDevice.current().play(.notification)
                } else {
                    self.restRemainingSeconds -= 1
                }
            }
        }
    }

    public func cancelRestTimer() {
        restTimer?.invalidate()
        restTimer = nil
        restRemainingSeconds = 0
    }
}

extension WatchWorkoutManager: HKWorkoutSessionDelegate {
    nonisolated public func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState,
        date: Date
    ) {
        Task { @MainActor in
            self.isRunning = (toState == .running)
        }
    }

    nonisolated public func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {}
}

extension WatchWorkoutManager: HKLiveWorkoutBuilderDelegate {
    nonisolated public func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    nonisolated public func workoutBuilder(
        _ workoutBuilder: HKLiveWorkoutBuilder,
        didCollectDataOf collectedTypes: Set<HKSampleType>
    ) {
        for type in collectedTypes {
            guard let quantityType = type as? HKQuantityType,
                  let statistics = workoutBuilder.statistics(for: quantityType) else { continue }

            Task { @MainActor in
                switch quantityType {
                case HKQuantityType.quantityType(forIdentifier: .heartRate):
                    let unit = HKUnit.count().unitDivided(by: .minute())
                    if let val = statistics.mostRecentQuantity()?.doubleValue(for: unit) {
                        self.heartRateBpm = Int(val.rounded())
                        WatchSessionClient.shared.sendTelemetry(
                            heartRate: self.heartRateBpm,
                            calories: self.activeCaloriesKcal
                        )
                    }
                case HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned):
                    if let val = statistics.sumQuantity()?.doubleValue(for: .kilocalorie()) {
                        self.activeCaloriesKcal = Int(val.rounded())
                    }
                default:
                    break
                }
            }
        }
    }
}
