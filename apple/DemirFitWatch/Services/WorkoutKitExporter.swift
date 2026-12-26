import Foundation
import WorkoutKit

/// Exports structured Berlika Zone 2 / interval conditioning workouts straight into Apple's native Workout app.
@available(watchOS 10.0, *)
public enum WorkoutKitExporter {
    public static func scheduleBerlikaCardioPlan() async throws {
        let warmup = WorkoutStep(
            goal: .time(3, .minutes),
            alert: .heartRate(zone: 1)
        )

        let hardBlock = IntervalBlock(
            steps: [
                IntervalStep(
                    .work,
                    step: WorkoutStep(
                        goal: .time(2, .minutes),
                        alert: .heartRate(zone: 3)
                    )
                ),
                IntervalStep(
                    .recovery,
                    step: WorkoutStep(
                        goal: .time(2, .minutes),
                        alert: .heartRate(zone: 2)
                    )
                )
            ],
            iterations: 4
        )

        let cooldown = WorkoutStep(
            goal: .time(3, .minutes),
            alert: .heartRate(zone: 1)
        )

        let custom = CustomWorkout(
            activity: .walking,
            location: .indoor,
            displayName: "Berlika Eğimli Yürüyüş & Bölge 2",
            warmup: warmup,
            blocks: [hardBlock],
            cooldown: cooldown
        )

        let plan = WorkoutPlan(.custom(custom))
        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: Date().addingTimeInterval(300)
        )
        await WorkoutScheduler.shared.schedule(plan, at: components)
    }
}
