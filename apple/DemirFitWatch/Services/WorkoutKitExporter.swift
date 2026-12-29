import DemirFitCore
import Foundation
import WorkoutKit

/// Exports structured Zone 2 & Swimming workouts straight into Apple's native Workout app.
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
            displayName: "Eğimli Yürüyüş & Bölge 2",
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

    public static func scheduleSwimPlan(_ swimPlan: SwimWorkoutPlan) async throws {
        let warmBlock = swimPlan.blocks.first(where: { $0.phaseTR == "Isınma" })
        let mainBlock = swimPlan.blocks.first(where: { $0.phaseTR == "Ana Set" })
        let coolBlock = swimPlan.blocks.first(where: { $0.phaseTR == "Soğuma" })

        let warmup = warmBlock.map { WorkoutStep(goal: .distance(Double($0.distanceMeters), .meters)) }
        let cooldown = coolBlock.map { WorkoutStep(goal: .distance(Double($0.distanceMeters), .meters)) }

        var blocks: [IntervalBlock] = []
        if let main = mainBlock {
            let work = IntervalStep(
                .work,
                step: WorkoutStep(goal: .distance(Double(main.distanceMeters), .meters))
            )
            let recovery = IntervalStep(
                .recovery,
                step: WorkoutStep(goal: .time(Double(max(10, main.restSeconds)), .seconds))
            )
            blocks.append(IntervalBlock(steps: [work, recovery], iterations: max(1, main.repeats)))
        }

        let custom = CustomWorkout(
            activity: .swimming,
            location: swimPlan.poolLength == .openWater ? .outdoor : .indoor,
            displayName: swimPlan.titleTR,
            warmup: warmup,
            blocks: blocks,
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
