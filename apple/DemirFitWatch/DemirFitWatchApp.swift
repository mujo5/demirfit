import SwiftUI

@main
struct DemirFitWatchApp: App {
    @StateObject private var workoutManager = WatchWorkoutManager.shared
    @StateObject private var sessionClient = WatchSessionClient.shared

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                if workoutManager.isRunning || sessionClient.currentPayload.workoutId != nil {
                    WatchActiveWorkoutView()
                } else {
                    WatchHomeView()
                }
            }
            .environmentObject(workoutManager)
            .environmentObject(sessionClient)
            .task {
                await workoutManager.requestAuthorization()
            }
        }
    }
}
