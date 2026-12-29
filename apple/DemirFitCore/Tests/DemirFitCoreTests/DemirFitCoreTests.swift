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

    func testWatchSEProEngines() {
        let high = SEReadinessEngine.calculateReadiness(
            input: SEReadinessInput(hrvMs: 62, restingHrBpm: 56, sleepHours: 8.1, baselineHrvMs: 50, baselineRhrBpm: 60),
            previousStrain: 45
        )
        XCTAssertGreaterThanOrEqual(high.score, 78)
        XCTAssertEqual(high.tierTR, "Tam Yük")

        let low = SEReadinessEngine.calculateReadiness(
            input: SEReadinessInput(hrvMs: 32, restingHrBpm: 67, sleepHours: 4.8, baselineHrvMs: 50, baselineRhrBpm: 60),
            previousStrain: 88
        )
        XCTAssertLessThan(low.score, 55)
        XCTAssertEqual(low.tierTR, "Aktif Toparlanma")

        let lockIn = SEReadinessEngine.evaluateZone2Lock(currentHr: 145, age: 29, restingHr: 60)
        XCTAssertTrue(lockIn.inZone)

        let swim = WatchBiometricsEngine.swimLapSummary(distanceMeters: 400, elapsedSeconds: 384, poolLengthMeters: 25, strokeCount: 240)
        XCTAssertEqual(swim.laps, 16)
        XCTAssertEqual(swim.swolfScore, 39)

        let bat = SEReadinessEngine.estimateSEBatteryDrain(durationMinutes: 60, mode: .strength, motionSleepEnabled: true)
        XCTAssertEqual(bat.drainPercent, 9)
        XCTAssertEqual(bat.savedPercent, 4)

        let analyzer = RepCadenceAnalyzer(profile: .horizontalPull)
        analyzer.configure(profile: .curlArc)
        XCTAssertGreaterThan(ExerciseMotionProfile.curlArc.project(ax: 0, ay: 1, az: 0, rotX: 2), 1.0)
    }

    func testHealthSafetyEngine() {
        let normal = HealthSafetyEngine.evaluateBloodPressure(systolic: 118, diastolic: 76)
        XCTAssertFalse(normal.avoidValsalva)

        let high = HealthSafetyEngine.evaluateBloodPressure(systolic: 145, diastolic: 92)
        XCTAssertTrue(high.avoidValsalva)
        XCTAssertTrue(high.preferZone2)

        let critical = HealthSafetyEngine.evaluateBloodPressure(systolic: 185, diastolic: 110)
        XCTAssertTrue(critical.pauseIntenseTraining)

        let cardio = HealthSafetyEngine.evaluateCardioHealth(vo2Max: 44.2, hrr1MinBpm: 28)
        XCTAssertEqual(cardio.vo2LabelTR, "İyi")
        XCTAssertEqual(cardio.hrrLabelTR, "İyi")

        let stress = HealthSafetyEngine.detectStressSignal(
            input: SEReadinessInput(hrvMs: 34, restingHrBpm: 67, sleepHours: 5.0, baselineHrvMs: 50, baselineRhrBpm: 60)
        )
        XCTAssertEqual(stress.level, "alert")

        XCTAssertEqual(HealthSafetyEngine.estimateHydrationMl(durationMinutes: 60, avgHrBpm: 140, saunaMinutes: 12), 1000)
        XCTAssertEqual(HealthSafetyEngine.breathingPhase(elapsedSeconds: 0).labelTR, "Nefes Al")
        XCTAssertEqual(HealthSafetyEngine.breathingPhase(elapsedSeconds: 5).labelTR, "Tut")
        XCTAssertEqual(HealthSafetyEngine.breathingPhase(elapsedSeconds: 10).labelTR, "Yavaşça Ver")
    }

    func testSmartCoachAdaptiveRecompositionEngines() {
        let catalog = CatalogRepository.shared
        let program = catalog.programs.first(where: { $0.id == "ppl-hypertrophy" })!
        let pushDay = program.days[0]
        let now = Date()

        // Mark push day as completed 6 hours ago so smart coach avoids it
        let recentPush = WorkoutSession(
            programId: program.id,
            dayId: pushDay.id,
            name: pushDay.name,
            startedAt: now.addingTimeInterval(-3600 * 7),
            endedAt: now.addingTimeInterval(-3600 * 6),
            exercises: pushDay.exercises.map { pe in
                ExerciseLog(
                    exerciseId: pe.exerciseId,
                    targetReps: pe.targetReps,
                    restSeconds: pe.restSeconds,
                    sets: (0..<4).map { _ in WorkoutSetLog(type: .normal, weight: 80, reps: 10, rpe: 8.5, completed: true) }
                )
            }
        )

        let lowReadinessInput = SEReadinessInput(hrvMs: 32, restingHrBpm: 67, sleepHours: 5.0, baselineHrvMs: 50, baselineRhrBpm: 60)
        let rec = SmartCoachEngine.recommendNextDay(program: program, sessions: [recentPush], readinessInput: lowReadinessInput, catalog: catalog, now: now)
        XCTAssertNotEqual(rec.day.id, pushDay.id)
        XCTAssertLessThan(rec.readinessScore, 65)
        XCTAssertEqual(rec.loadScaleMultiplier, 0.88)
        XCTAssertEqual(rec.setDelta, -1)
        XCTAssertNotNil(rec.autoRegulatedNoteTR)

        let bench = catalog.exerciseById["barbell-bench-press"]!
        let adjusted = SmartCoachEngine.suggestAdjustedTarget(for: bench, history: [recentPush], readinessScore: rec.readinessScore)
        XCTAssertNotNil(adjusted)
        XCTAssertLessThan(adjusted!.suggestedWeightKg, 82.5)

        let baseTargets = DailyNutritionTargets(calories: 2400, proteinG: 150, carbsG: 240, fatG: 70, waterMl: 2800)
        let bio = UserBiometrics(sex: .male, age: 29, heightCm: 178, weightKg: 80, activity: .moderate, goal: .cut)
        let trainRx = SmartCoachEngine.dailyNutritionPrescription(biometrics: bio, baseTargets: baseTargets, isStrengthDay: true, hadCardioOrSwim: true, saunaCount: 1)
        let restRx = SmartCoachEngine.dailyNutritionPrescription(biometrics: bio, baseTargets: baseTargets, isStrengthDay: false, hadCardioOrSwim: false, saunaCount: 0)
        XCTAssertGreaterThan(trainRx.calories, restRx.calories)
        XCTAssertGreaterThan(trainRx.carbsG, restRx.carbsG)
        XCTAssertEqual(trainRx.proteinG, 160)
        XCTAssertGreaterThan(trainRx.waterMl, restRx.waterMl)

        let measurements = [
            BodyMeasurement(date: now.addingTimeInterval(-86400 * 10), weightKg: 80.5),
            BodyMeasurement(date: now.addingTimeInterval(-86400 * 5), weightKg: 80.1),
            BodyMeasurement(date: now, weightKg: 79.8),
        ]
        let report = SmartCoachEngine.weeklyCoachCheckIn(sessions: [recentPush], measurements: measurements, catalog: catalog, now: now)
        XCTAssertEqual(report.activeDays7d, 1)
        XCTAssertGreaterThan(report.workingSets7d, 0)
        XCTAssertNotNil(report.weeklyWeightDeltaKg)
        XCTAssertFalse(report.headlineTR.isEmpty)
    }

    func testFormPoseAnalyzerSquatAndPressReps() {
        let counter = LiveFormRepCounter()

        // Synthetic Squat: standing (~170 deg) -> deep bottom (~85 deg) -> standing (~170 deg)
        let hipStand = PosePoint2D(x: 0.5, y: 0.55)
        let kneeStand = PosePoint2D(x: 0.52, y: 0.32)
        let ankleStand = PosePoint2D(x: 0.50, y: 0.10)
        let wristStand = PosePoint2D(x: 0.50, y: 0.72)

        _ = counter.process(shoulder: nil, elbow: nil, wrist: wristStand, hip: hipStand, knee: kneeStand, ankle: ankleStand, mode: .squat)

        // Bottom (~85 deg knee angle)
        let hipBottom = PosePoint2D(x: 0.30, y: 0.34)
        let kneeBottom = PosePoint2D(x: 0.52, y: 0.32)
        let ankleBottom = PosePoint2D(x: 0.50, y: 0.10)
        let wristBottom = PosePoint2D(x: 0.42, y: 0.52)
        let mid = counter.process(shoulder: nil, elbow: nil, wrist: wristBottom, hip: hipBottom, knee: kneeBottom, ankle: ankleBottom, mode: .squat)
        XCTAssertTrue(mid.isGoodDepth)
        XCTAssertLessThanOrEqual(mid.primaryAngleDeg, 95)

        // Lockout
        let end = counter.process(shoulder: nil, elbow: nil, wrist: wristStand, hip: hipStand, knee: kneeStand, ankle: ankleStand, mode: .squat)
        XCTAssertEqual(end.repCount, 1)
        XCTAssertTrue(end.isGoodDepth)
        XCTAssertEqual(end.wristTrack.count, 3)

        // Synthetic Press: extended (~165 deg) -> bottom (~82 deg) -> lockout (~165 deg)
        counter.reset()
        let sh = PosePoint2D(x: 0.30, y: 0.40)
        let elExt = PosePoint2D(x: 0.30, y: 0.62)
        let wrExt = PosePoint2D(x: 0.34, y: 0.84)
        _ = counter.process(shoulder: sh, elbow: elExt, wrist: wrExt, hip: nil, knee: nil, ankle: nil, mode: .press)

        let elBot = PosePoint2D(x: 0.48, y: 0.42)
        let wrBot = PosePoint2D(x: 0.46, y: 0.64)
        let pMid = counter.process(shoulder: sh, elbow: elBot, wrist: wrBot, hip: nil, knee: nil, ankle: nil, mode: .press)
        XCTAssertLessThanOrEqual(pMid.primaryAngleDeg, 92)

        let pEnd = counter.process(shoulder: sh, elbow: elExt, wrist: wrExt, hip: nil, knee: nil, ankle: nil, mode: .press)
        XCTAssertEqual(pEnd.repCount, 1)
    }

    func testUniversalGymSetupAndShareRoundTrip() {
        let catalog = CatalogRepository.shared
        let validIds = Set(catalog.equipment.map(\.id))

        for preset in GymTemplatePreset.allCases {
            let ids = GymSetupEngine.equipmentIds(for: preset, catalog: catalog)
            XCTAssertFalse(ids.isEmpty, "\(preset.rawValue) şablonu boş olmamalı")
            XCTAssertTrue(ids.allSatisfy { validIds.contains($0) })
        }

        let extracted = GymSetupEngine.extractFromText("Salonda bench press, leg press, kablo, dambıl, havuz ve sauna var. Salı kapalı.", catalog: catalog)
        XCTAssertTrue(extracted.equipmentIds.contains("leg_press_machine"))
        XCTAssertTrue(extracted.equipmentIds.contains("dumbbell"))
        XCTAssertTrue(extracted.closedDays.contains("Salı"))
        XCTAssertTrue(extracted.recoveryAmenities.contains("Havuz"))
        XCTAssertTrue(extracted.recoveryAmenities.contains("Sauna / Hamam"))

        let customGym = GymFacility(
            id: "test-gym-1",
            name: "Merkez Fitness",
            city: "İstanbul",
            address: "",
            phone: "",
            sourceUrl: "",
            hours: "07:00 – 23:00",
            closedDays: ["Salı"],
            equipmentBrand: "Karma",
            analysisSummary: "Test salonu.",
            recoveryAmenities: ["Sauna / Hamam"],
            verifiedEquipmentIds: ["dumbbell", "flat_bench", "barbell", "leg_press_machine"],
            unverifiedEquipmentIds: [],
            availableEquipmentIds: ["dumbbell", "flat_bench", "barbell", "leg_press_machine"],
            isCustom: true
        )
        let url = GymSetupEngine.encodeGymShareURL(customGym)
        guard let token = url.components(separatedBy: "importGym=").last else {
            return XCTFail("importGym token üretilemedi")
        }
        let decoded = GymSetupEngine.decodeGymShareToken(token, catalog: catalog)
        XCTAssertNotNil(decoded)
        XCTAssertEqual(decoded?.name, "Merkez Fitness")
        XCTAssertEqual(decoded?.closedDays, ["Salı"])
        XCTAssertEqual(Set(decoded?.availableEquipmentIds ?? []), Set(customGym.availableEquipmentIds))
        XCTAssertNil(GymSetupEngine.decodeGymShareToken("bad-token", catalog: catalog))
    }
}
