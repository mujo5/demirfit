import Foundation
import UserNotifications

@MainActor
final class RestNotificationManager {
    static let shared = RestNotificationManager()
    private let restIdentifier = "demirfit.rest.done"

    private init() {}

    func requestAuthorizationIfNeeded() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        }
    }

    func scheduleRestFinished(in seconds: TimeInterval, nextExerciseName: String?) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [restIdentifier])
        guard seconds >= 3 else { return }

        let content = UNMutableNotificationContent()
        content.title = "Dinlenme Bitti"
        if let name = nextExerciseName, !name.isEmpty {
            content.body = "Sıradaki set için hazır: \(name)"
        } else {
            content.body = "Yeni sete geçebilirsin."
        }
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let request = UNNotificationRequest(identifier: restIdentifier, content: content, trigger: trigger)
        center.add(request)
    }

    func cancelRestNotification() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [restIdentifier])
    }
}
