import DemirFitCore
import Foundation
import HealthKit
import WatchKit
import WidgetKit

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
    @Published public var selectedPoolLength: SwimPoolLength = .m25
    @Published public var swimStrokeStyleTR: String = "Serbest"
    @Published public var swimDistanceMeters: Int = 0
    @Published public var swimLapCount: Int = 0
    @Published public var swimStrokeCount: Int = 0
    @Published public var swimSwolfScore: Int?
    @Published public var swimDpsMeters: Double?
    @Published public var swimSpm: Int?
    @Published public var swimEfficiencyTR: String?
    @Published public var swimPacePer100mSec: Int?
    @Published public var zone2Lock: Zone2LockStatus?
    @Published public var tempoMetronomeEnabled = false
    @Published public var tempoPhaseLabelTR = ""
    @Published public var breathingPhase: BreathingPhase?
    @Published public var isMotionSleepingForBattery = false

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
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.quantityType(forIdentifier: .distanceSwimming)!,
            HKObjectType.quantityType(forIdentifier: .swimmingStrokeCount)!,
            HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN)!,
            HKObjectType.quantityType(forIdentifier: .restingHeartRate)!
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
        self.swimDistanceMeters = 0
        self.swimLapCount = 0
        self.swimStrokeCount = 0
        self.swimSwolfScore = nil
        self.swimDpsMeters = nil
        self.swimSpm = nil
        self.swimStrokeStyleTR = "Serbest"
        self.swimEfficiencyTR = nil
        self.swimPacePer100mSec = nil
        self.zone2Lock = nil
        self.tempoPhaseLabelTR = ""

        let config = HKWorkoutConfiguration()
        switch mode {
        case .strength:
            config.activityType = .traditionalStrengthTraining
            config.locationType = .indoor
        case .berlikaSwim25m:
            config.activityType = .swimming
            if selectedPoolLength == .openWater {
                config.swimmingLocationType = .openWater
            } else {
                config.swimmingLocationType = .pool
                config.lapLength = HKQuantity(unit: .meter(), doubleValue: selectedPoolLength.meters)
            }
            enableWaterLock()
        case .saunaRecovery:
            config.activityType = .mindAndBody
            config.locationType = .indoor
            WatchVoiceCoach.shared.announceSaunaReminder()
        case .cardioZone2:
            config.activityType = .walking
            config.locationType = .indoor
        case .cooldownBreathing:
            config.activityType = .mindAndBody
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
        updateMotionBatteryState(isResting: false)
        startSessionTicker()
        WKInterfaceDevice.current().play(.start)
    }

    /// Apple Watch SE battery saver: only keep 50 Hz CoreMotion running during active strength sets.
    private func updateMotionBatteryState(isResting: Bool) {
        let shouldRun = WatchBiometricsEngine.seBatteryMotionActive(mode: mode, isResting: isResting)
        if shouldRun {
            MotionRepDetector.shared.startSetTracking()
            isMotionSleepingForBattery = false
        } else {
            MotionRepDetector.shared.stopSetTracking()
            isMotionSleepingForBattery = (mode == .strength && isResting)
        }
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
        isMotionSleepingForBattery = false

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
        WatchStandaloneStore.shared.syncComplicationSnapshot(weeklyWorkouts: 1)
        WidgetCenter.shared.reloadAllTimelines()
        WKInterfaceDevice.current().play(.stop)
    }

    public func startRestCountdown(seconds: Int) {
        cancelRestTimer()
        targetRestSec = max(15, seconds)
        restRemainingSeconds = targetRestSec
        restStartDate = Date()
        peakHrDuringSet = max(peakHrDuringSet, heartRateBpm > 0 ? heartRateBpm : 142)

        // SE battery saver: sleep 50 Hz CoreMotion during rest
        updateMotionBatteryState(isResting: true)
        WatchVoiceCoach.shared.announceSetCompleted(restSeconds: targetRestSec)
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

                let cue = WatchBiometricsEngine.restHapticCue(
                    remainingSeconds: self.restRemainingSeconds,
                    readiness: readiness
                )

                switch cue {
                case .tenSecondsLeft:
                    WKInterfaceDevice.current().play(.click)
                    WatchVoiceCoach.shared.announceTenSecondsLeft()
                case .hrHighExtend:
                    WKInterfaceDevice.current().play(.retry)
                    WatchVoiceCoach.shared.announceHighHeartRateExtend()
                case .restFinished:
                    let store = WatchStandaloneStore.shared
                    let nextName = store.currentExerciseMeta?.name ?? WatchSessionClient.shared.currentPayload.currentExerciseName
                    let nextW = store.currentSetLog?.weight ?? WatchSessionClient.shared.currentPayload.targetWeightKg
                    let nextR = store.currentSetLog?.reps ?? WatchSessionClient.shared.currentPayload.targetReps
                    WKInterfaceDevice.current().play(.notification)
                    WatchVoiceCoach.shared.announceRestFinished(nextExercise: nextName, weightKg: nextW, reps: nextR)
                case .readyEarly, .none:
                    break
                }

                if self.restRemainingSeconds <= 1 {
                    self.cancelRestTimer()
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
        if isRunning {
            updateMotionBatteryState(isResting: false)
        }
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
                } else if self.mode == .cardioZone2 {
                    let curHr = self.heartRateBpm > 0 ? self.heartRateBpm : 128
                    let lock = SEReadinessEngine.evaluateZone2Lock(currentHr: curHr)
                    self.zone2Lock = lock
                    if !lock.inZone && self.elapsedSeconds % 10 == 0 {
                        WKInterfaceDevice.current().play(lock.hapticHint == "retry" ? .retry : .directionUp)
                    }
                } else if self.mode == .cooldownBreathing {
                    let prevLabel = self.breathingPhase?.labelTR
                    let phase = HealthSafetyEngine.breathingPhase(elapsedSeconds: self.elapsedSeconds)
                    self.breathingPhase = phase
                    if prevLabel != phase.labelTR {
                        if phase.labelTR == "Nefes Al" {
                            WKInterfaceDevice.current().play(.directionUp)
                        } else if phase.labelTR == "Yavaşça Ver" {
                            WKInterfaceDevice.current().play(.directionDown)
                        }
                    }
                    if self.elapsedSeconds == 120 {
                        WKInterfaceDevice.current().play(.success)
                    }
                } else if self.mode == .strength && self.tempoMetronomeEnabled && self.restRemainingSeconds == 0 {
                    // 3-1-1 haptic tempo metronome for eyes-free Apple Watch SE lifting
                    let phase = self.elapsedSeconds % 5
                    if phase < 3 {
                        self.tempoPhaseLabelTR = "İniş (\(3 - phase)s)"
                        WKInterfaceDevice.current().play(.click)
                    } else if phase == 3 {
                        self.tempoPhaseLabelTR = "Dip (1s)"
                    } else {
                        self.tempoPhaseLabelTR = "İtiş! (1s)"
                        WKInterfaceDevice.current().play(.start)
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
    nonisolated public func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {
        guard let event = workoutBuilder.workoutEvents.last else { return }
        if event.type == .lap || event.type == .segment {
            let strokeRaw = (event.metadata?[HKMetadataKeySwimmingStrokeStyle] as? NSNumber)?.intValue
            Task { @MainActor in
                WKInterfaceDevice.current().play(.click)
                if let raw = strokeRaw, let style = HKSwimmingStrokeStyle(rawValue: raw) {
                    switch style {
                    case .freestyle: self.swimStrokeStyleTR = "Serbest"
                    case .backstroke: self.swimStrokeStyleTR = "Sırtüstü"
                    case .breaststroke: self.swimStrokeStyleTR = "Kurbağalama"
                    case .butterfly: self.swimStrokeStyleTR = "Kelebek"
                    case .kickboard: self.swimStrokeStyleTR = "Ayak Tahtası"
                    default: self.swimStrokeStyleTR = "Karışık"
                    }
                }
            }
        }
    }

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
                case HKQuantityType.quantityType(forIdentifier: .distanceSwimming):
                    if let val = statistics.sumQuantity()?.doubleValue(for: .meter()) {
                        let detail = SwimEngine.analyzeSession(
                            distanceMeters: Int(val.rounded()),
                            totalSeconds: self.elapsedSeconds,
                            restSeconds: 0,
                            poolLength: self.selectedPoolLength,
                            strokeCount: self.swimStrokeCount > 0 ? self.swimStrokeCount : nil
                        )
                        self.swimDistanceMeters = detail.meters
                        self.swimLapCount = detail.laps
                        self.swimPacePer100mSec = detail.movingPacePer100mSec
                        self.swimSwolfScore = detail.swolfScore
                        self.swimDpsMeters = detail.dpsMeters
                        self.swimSpm = detail.spm
                        self.swimEfficiencyTR = detail.efficiencyTR
                    }
                case HKQuantityType.quantityType(forIdentifier: .swimmingStrokeCount):
                    if let val = statistics.sumQuantity()?.doubleValue(for: .count()) {
                        self.swimStrokeCount = Int(val.rounded())
                    }
                default:
                    break
                }
            }
        }
    }
}
