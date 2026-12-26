import SwiftUI

@main
struct DemirFitWatchApp: App {
    @StateObject private var workoutManager = WatchWorkoutManager.shared
    @StateObject private var sessionClient = WatchSessionClient.shared
    @StateObject private var standaloneStore = WatchStandaloneStore.shared
    @StateObject private var motionDetector = MotionRepDetector.shared
    @StateObject private var voiceCoach = WatchVoiceCoach.shared

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                if workoutManager.isRunning || standaloneStore.activeWorkout != nil || sessionClient.currentPayload.workoutId != nil {
                    WatchActiveWorkoutView()
                } else {
                    WatchHomeView()
                }
            }
            .environmentObject(workoutManager)
            .environmentObject(sessionClient)
            .environmentObject(standaloneStore)
            .environmentObject(motionDetector)
            .environmentObject(voiceCoach)
            .task {
                await workoutManager.requestAuthorization()
            }
        }
    }
}
