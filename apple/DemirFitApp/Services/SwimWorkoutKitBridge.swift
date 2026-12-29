import DemirFitCore
import Foundation
import WorkoutKit

@MainActor
enum SwimWorkoutKitBridge {
    static func sendSwimPlanToWatch(_ swimPlan: SwimWorkoutPlan) async -> (ok: Bool, messageTR: String) {
        if #available(iOS 17.0, *) {
            let auth = await WorkoutScheduler.shared.requestAuthorization()
            guard auth == .authorized else {
                return (false, "Apple Antrenman (WorkoutKit) izni verilmedi. Ayarlar'dan izin verebilirsin.")
            }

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
            let comps = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute],
                from: Date().addingTimeInterval(300)
            )
            await WorkoutScheduler.shared.schedule(plan, at: comps)
            return (true, "Yüzme seti Apple Watch Antrenman uygulamasına gönderildi ✓")
        } else {
            return (false, "WorkoutKit için iOS 17 veya üzeri gerekir.")
        }
    }
}
