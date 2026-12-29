import DemirFitCore
import Foundation
import WatchConnectivity

public final class WatchConnectivityManager: NSObject, ObservableObject, WCSessionDelegate {
    public static let shared = WatchConnectivityManager()

    @Published public var isPaired = false
    @Published public var isWatchAppInstalled = false
    @Published public var isReachable = false
    @Published public var statusTextTR = "Watch SE kontrol ediliyor..."
    @Published public var liveHeartRateBpm: Int?
    @Published public var liveCaloriesKcal: Int?

    public var onCompletedSetFromWatch: ((WatchSyncPayload.CompletedSetEvent) -> Void)?
    public var onStandaloneWorkoutReceived: ((WorkoutSession) -> Void)?

    private override init() {
        super.init()
        if WCSession.isSupported() {
            let session = WCSession.default
            session.delegate = self
            session.activate()
        } else {
            statusTextTR = "Bu cihaz WatchConnectivity desteklemiyor"
        }
    }

    public func refreshStatus() {
        guard WCSession.isSupported() else { return }
        let s = WCSession.default
        DispatchQueue.main.async {
            self.isPaired = s.isPaired
            self.isWatchAppInstalled = s.isWatchAppInstalled
            self.isReachable = s.isReachable
            if s.isReachable {
                self.statusTextTR = "Canlı bağlı · Nabız ve titreşim hazır"
            } else if s.isPaired && s.isWatchAppInstalled {
                self.statusTextTR = "Eşli · Saat uyanınca otomatik bağlanır"
            } else if s.isPaired {
                self.statusTextTR = "Saat eşli · DemirFit Watch yüklenmesi bekleniyor"
            } else {
                self.statusTextTR = "Eşli Apple Watch bulunamadı"
            }
        }
    }

    public func sendSyncPayload(_ payload: WatchSyncPayload) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        guard let data = try? JSONEncoder().encode(payload) else { return }

        let message: [String: Any] = ["payload": data]
        if session.isReachable {
            session.sendMessage(message, replyHandler: nil, errorHandler: nil)
        } else {
            try? session.updateApplicationContext(message)
        }
    }

    public func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        refreshStatus()
    }

    public func sessionDidBecomeInactive(_ session: WCSession) {}

    public func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    public func sessionWatchStateDidChange(_ session: WCSession) {
        refreshStatus()
    }

    public func sessionReachabilityDidChange(_ session: WCSession) {
        refreshStatus()
    }

    public func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let data = userInfo["standaloneWorkout"] as? Data,
              let workout = try? JSONDecoder().decode(WorkoutSession.self, from: data) else {
            return
        }
        DispatchQueue.main.async {
            self.onStandaloneWorkoutReceived?(workout)
        }
    }

    public func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let data = message["payload"] as? Data,
              let decoded = try? JSONDecoder().decode(WatchSyncPayload.self, from: data) else {
            return
        }
        DispatchQueue.main.async {
            if let hr = decoded.heartRateBpm {
                self.liveHeartRateBpm = hr
            }
            if let kcal = decoded.activeCaloriesKcal {
                self.liveCaloriesKcal = kcal
            }
            if let event = decoded.completedSetEvent {
                self.onCompletedSetFromWatch?(event)
            }
        }
    }
}
