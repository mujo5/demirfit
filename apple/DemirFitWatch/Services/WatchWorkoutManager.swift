import DemirFitCore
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
    private var sessionTimer: Timer?
    private var hrSamples: [Int] = []
    private var peakHrDuringSet: Int = 128
    private var restStartDate: Date?
    private var targetRestSec: Int = 90

    @Published public var isRunning = false
    @Published public var mode: WatchWorkoutMode = .strength
    @Published public var heartRateBpm: Int = 0
    @Published public var activeCaloriesKcal: Int = 0
    @Published public var elapsedSeconds: Int = 0
    @Published public var restRemainingSeconds: Int = 0
    @Published public var restReadiness: RestReadinessResult?
    @Published public var saunaSafety: SaunaSafetyResult?
    @Published public var strainScore: Int = 0
    @Published public var waterLockEnabled = false

    public var heartRateZone: Int {
        WatchBiometricsEngine.zone(for: max(60, heartRateBpm))
    }

    public var averageHeartRate: Int? {
        guard !hrSamples.isEmpty else { return heartRateBpm > 0 ? heartRateBpm : nil }
        return hrSamples.reduce(0, +) / hrSamples.count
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

    public func startSession(mode: WatchWorkoutMode = .strength) {
        guard !isRunning else { return }
        self.mode = mode
        self.elapsedSeconds = 0
        self.hrSamples.removeAll()
        self.saunaSafety = nil
        self.restReadiness = nil
        self.strainScore = 0

        let config = HKWorkoutConfiguration()
        switch mode {
        case .strength:
            config.activityType = .traditionalStrengthTraining
            config.locationType = .indoor
        case .berlikaSwim25m:
            config.activityType = .swimming
            config.swimmingLocationType = .pool
            config.lapLength = HKQuantity(unit: .meter(), doubleValue: 25)
            enableWaterLock()
        case .saunaRecovery:
            config.activityType = .mindAndBody
            config.locationType = .indoor
        case .cardioZone2:
            config.activityType = .walking
            config.locationType = .indoor
        }

        if HKHealthStore.isHealthDataAvailable() {
            do {
                let newSession = try HKWorkoutSession(healthStore: healthStore, configuration: config)
                let newBuilder = newSession.associatedWorkoutBuilder()
                newBuilder.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: config)

                newSession.delegate = self
                newBuilder.delegate = self

                let startDate = Date()
                newSession.startActivity(with: startDate)
                newBuilder.beginCollection(withStart: startDate) { _, _ in }
                if #available(watchOS 10.0, *) {
                    Task { try? await newSession.startMirroringToCompanionDevice() }
                }

                self.session = newSession
                self.builder = newBuilder
            } catch {
                // Keep UI running gracefully on unsupported simulators
            }
        }

        self.isRunning = true
        if mode == .strength {
            MotionRepDetector.shared.startSetTracking()
        }
        startSessionTicker()
        WKInterfaceDevice.current().play(.start)
    }

    public func enableWaterLock() {
        WKInterfaceDevice.current().enableWaterLock()
        waterLockEnabled = true
    }

    public func endSession() {
        sessionTimer?.invalidate()
        sessionTimer = nil
        cancelRestTimer()
        MotionRepDetector.shared.stopSetTracking()

        if let session, let builder {
            session.end()
            builder.endCollection(withEnd: Date()) { _, _ in
                builder.finishWorkout { _, _ in }
            }
        }
        self.session = nil
        self.builder = nil
        self.isRunning = false
        self.waterLockEnabled = false

        WatchStandaloneStore.shared.finishAndQueueForIPhone(
            calories: activeCaloriesKcal,
            avgHr: averageHeartRate
        )
        WKInterfaceDevice.current().play(.stop)
    }

    public func startRestCountdown(seconds: Int) {
        cancelRestTimer()
        targetRestSec = max(15, seconds)
        restRemainingSeconds = targetRestSec
        restStartDate = Date()
        peakHrDuringSet = max(peakHrDuringSet, heartRateBpm > 0 ? heartRateBpm : 142)
        WKInterfaceDevice.current().play(.success)

        restTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                let elapsed = Int(Date().timeIntervalSince(self.restStartDate ?? Date()))
                let curHr = self.heartRateBpm > 0 ? self.heartRateBpm : 118
                let readiness = WatchBiometricsEngine.evaluateRestReadiness(
                    peakHr: self.peakHrDuringSet,
                    currentHr: curHr,
                    elapsedRestSec: elapsed,
                    targetRestSec: self.targetRestSec
                )
                self.restReadiness = readiness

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

    public func adjustRest(deltaSeconds: Int) {
        restRemainingSeconds = max(0, restRemainingSeconds + deltaSeconds)
        targetRestSec = max(15, targetRestSec + deltaSeconds)
    }

    public func cancelRestTimer() {
        restTimer?.invalidate()
        restTimer = nil
        restRemainingSeconds = 0
        restStartDate = nil
    }

    private func startSessionTicker() {
        sessionTimer?.invalidate()
        sessionTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.elapsedSeconds += 1
                let mins = Double(self.elapsedSeconds) / 60.0
                if let avg = self.averageHeartRate {
                    self.strainScore = WatchBiometricsEngine.strainScore(avgHr: avg, durationMinutes: mins)
                }
                if self.mode == .saunaRecovery {
                    let curHr = self.heartRateBpm > 0 ? self.heartRateBpm : 108
                    let safety = WatchBiometricsEngine.evaluateSaunaSafety(currentHr: curHr, elapsedMinutes: mins)
                    self.saunaSafety = safety
                    if safety.isCritical {
                        WKInterfaceDevice.current().play(.directionUp)
                    }
                }
            }
        }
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
                        let bpm = Int(val.rounded())
                        self.heartRateBpm = bpm
                        self.hrSamples.append(bpm)
                        if bpm > self.peakHrDuringSet { self.peakHrDuringSet = bpm }
                        WatchSessionClient.shared.sendTelemetry(
                            heartRate: bpm,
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
