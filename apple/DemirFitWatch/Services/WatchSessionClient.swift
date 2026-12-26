import DemirFitCore
import Foundation
import WatchConnectivity

public final class WatchSessionClient: NSObject, ObservableObject, WCSessionDelegate {
    public static let shared = WatchSessionClient()

    @Published public var currentPayload = WatchSyncPayload()
    @Published public var weightAdjustment: Double = 0
    @Published public var repsAdjustment: Int = 0

    private override init() {
        super.init()
        if WCSession.isSupported() {
            let session = WCSession.default
            session.delegate = self
            session.activate()
        }
    }

    public func sendCompletedSet(restSeconds: Int = 90) {
        guard let exerciseId = currentPayload.currentExerciseId else { return }
        let finalWeight = max(0, currentPayload.targetWeightKg + weightAdjustment)
        let finalReps = max(1, currentPayload.targetReps + repsAdjustment)

        var reply = currentPayload
        reply.completedSetEvent = .init(
            exerciseId: exerciseId,
            setIndex: max(0, currentPayload.currentSetNumber - 1),
            weightKg: finalWeight,
            reps: finalReps
        )
        send(payload: reply)
        weightAdjustment = 0
        repsAdjustment = 0

        Task { @MainActor in
            WatchWorkoutManager.shared.startRestCountdown(seconds: restSeconds)
        }
    }

    public func sendTelemetry(heartRate: Int, calories: Int) {
        var telemetry = currentPayload
        telemetry.heartRateBpm = heartRate
        telemetry.activeCaloriesKcal = calories
        telemetry.completedSetEvent = nil
        send(payload: telemetry)
    }

    private func send(payload: WatchSyncPayload) {
        guard WCSession.isSupported(), WCSession.default.isReachable,
              let data = try? JSONEncoder().encode(payload) else { return }
        WCSession.default.sendMessage(["payload": data], replyHandler: nil, errorHandler: nil)
    }

    public func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {}

    public func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        handle(message)
    }

    public func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        handle(applicationContext)
    }

    private func handle(_ dict: [String: Any]) {
        guard let data = dict["payload"] as? Data,
              let decoded = try? JSONDecoder().decode(WatchSyncPayload.self, from: data) else {
            return
        }
        DispatchQueue.main.async {
            self.currentPayload = decoded
            self.weightAdjustment = 0
            self.repsAdjustment = 0
            if let map = decoded.lastPerformanceMap {
                Task { @MainActor in
                    WatchStandaloneStore.shared.mergeSyncedPerformances(map)
                }
            }
            if let restEnd = decoded.restEndTimestamp, restEnd > Date() {
                let remaining = Int(restEnd.timeIntervalSinceNow.rounded(.up))
                Task { @MainActor in
                    WatchWorkoutManager.shared.startRestCountdown(seconds: remaining)
                }
            }
        }
    }
}
