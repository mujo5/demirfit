import XCTest
@testable import DemirFitCore

final class DemirFitCoreTests: XCTestCase {
    func testCatalogFullCoverage() {
        let catalog = CatalogRepository.shared
        XCTAssertEqual(catalog.equipment.count, 30)
        XCTAssertEqual(catalog.exercises.count, 52)
        XCTAssertEqual(catalog.gyms.count, 4)
        XCTAssertEqual(catalog.programs.count, 4)

        let usedEq = Set(catalog.exercises.map(\.equipmentId))
        XCTAssertEqual(usedEq.count, 30, "Her ekipmanın en az 1 birincil egzersizi olmalı")

        let coveredMuscles = Set(catalog.exercises.flatMap(\.primaryMuscles))
        XCTAssertEqual(coveredMuscles.count, 17, "17/17 kas grubu birincil hedef olarak kapsanmalı")
    }

    func testRecoveryAndMesocycleEngines() {
        let bench = CatalogRepository.shared.exerciseById["barbell-bench-press"]!
        let fresh = WorkoutSession(
            name: "İtiş",
            startedAt: Date().addingTimeInterval(-3600 * 4),
            endedAt: Date().addingTimeInterval(-3600 * 3),
            exercises: [
                ExerciseLog(
                    exerciseId: bench.id,
                    targetReps: "6-8",
                    restSeconds: 150,
                    sets: (0..<4).map { _ in WorkoutSetLog(type: .normal, weight: 80, reps: 8, rpe: 9.5, completed: true) }
                )
            ]
        )

        let rec = MuscleRecoveryEngine.calculateRecovery(sessions: [fresh])
        XCTAssertLessThan(rec["chest"]!.readinessPercent, rec["quads"]!.readinessPercent)
        XCTAssertEqual(rec["quads"]!.readinessPercent, 100)

        let deload = MesocycleEngine.prescription(for: MesocycleState(totalWeeks: 5, currentWeek: 2, isDeloadActive: true))
        XCTAssertEqual(deload.weightMultiplier, 0.85)
    }

    func testBerlikaProgramGeneratorUsesOnlyAvailableEquipment() {
        let catalog = CatalogRepository.shared
        let berlika = catalog.gymById["berlika-meram"]!
        let allowed = Set(berlika.availableEquipmentIds)
        let program = ProgramGeneratorEngine.generateProgram(for: berlika, daysPerWeek: 4, goal: .hypertrophy, catalog: catalog)
        XCTAssertEqual(program.days.count, 4)
        for day in program.days {
            XCTAssertFalse(day.name.contains("Pazartesi"))
            for pe in day.exercises {
                XCTAssertTrue(allowed.contains(catalog.exerciseById[pe.exerciseId]!.equipmentId))
            }
        }
    }

    func testTrainingAnalyticsEngine() {
        let now = Date()
        let benchSession = WorkoutSession(
            name: "İtiş",
            startedAt: now.addingTimeInterval(-3600 * 12),
            endedAt: now.addingTimeInterval(-3600 * 11),
            exercises: [
                ExerciseLog(
                    exerciseId: "barbell-bench-press",
                    targetReps: "6-8",
                    restSeconds: 150,
                    sets: (0..<4).map { _ in WorkoutSetLog(type: .normal, weight: 80, reps: 8, completed: true) }
                )
            ]
        )
        let volume = MuscleVolumeEngine.weeklyMuscleVolume(sessions: [benchSession], referenceDate: now)
        let balance = TrainingAnalyticsEngine.muscleBalance(from: volume)
        XCTAssertEqual(balance.pushPullStatusTR, "İtiş Baskın")
        XCTAssertGreaterThan(balance.pushSets, balance.pullSets)

        let tonnage = TrainingAnalyticsEngine.tonnageSeries(sessions: [benchSession])
        XCTAssertEqual(tonnage.count, 1)
        XCTAssertEqual(tonnage[0].tonnageKg, 2560)

        let weights = [
            BodyMeasurement(date: now.addingTimeInterval(-86400 * 2), weightKg: 80.0),
            BodyMeasurement(date: now.addingTimeInterval(-86400), weightKg: 79.0),
            BodyMeasurement(date: now, weightKg: 78.0),
        ]
        let rolling = TrainingAnalyticsEngine.rollingWeightAverage(measurements: weights, window: 3)
        XCTAssertEqual(rolling.last?.rollingAvgKg, 79.0)
    }
}
