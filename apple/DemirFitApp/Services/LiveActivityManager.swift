import ActivityKit
import Foundation

@MainActor
public final class LiveActivityManager {
    public static let shared = LiveActivityManager()
    private var currentActivity: Activity<DemirFitWorkoutAttributes>?

    public func start(workoutName: String, state: DemirFitWorkoutAttributes.ContentState) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attributes = DemirFitWorkoutAttributes(workoutName: workoutName)
        do {
            currentActivity = try Activity.request(
                attributes: attributes,
                content: .init(state: state, staleDate: nil),
                pushType: nil
            )
        } catch {
            // Silently ignore if simulator or permissions disallow
        }
    }

    public func update(state: DemirFitWorkoutAttributes.ContentState) async {
        guard let activity = currentActivity else { return }
        await activity.update(.init(state: state, staleDate: nil))
    }

    public func end() async {
        guard let activity = currentActivity else { return }
        await activity.end(nil, dismissalPolicy: .immediate)
        currentActivity = nil
    }
}
